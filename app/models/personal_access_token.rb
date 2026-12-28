# frozen_string_literal: true

require 'digest'
require 'securerandom'

class PersonalAccessToken < ApplicationRecord
  TOKEN_PREFIX = 'zlt_'
  DISPLAY_PREFIX_LENGTH = 8
  LAST_USED_THROTTLE = 5.minutes
  LEGACY_SCOPES = %w[api:read api:write graphql:read graphql:write mcp:read].freeze
  CE_SCOPE_GROUPS = {
    'api' => %w[api:read api:write].freeze,
    'graphql' => %w[graphql:read graphql:write].freeze
  }.freeze

  AuthResult = Data.define(:status, :token, :user) do
    def ok?
      status == :ok
    end

    def unauthorized?
      status == :unauthorized
    end

    def forbidden?
      status == :forbidden
    end
  end

  belongs_to :user

  validates :name, presence: true, length: { maximum: 100 }
  validates :description, length: { maximum: 500 }, allow_blank: true
  validates :token_prefix, presence: true
  validates :token_digest, presence: true, uniqueness: true
  validate :scopes_must_be_non_empty_array

  scope :active, -> { where(revoked_at: nil).where('expires_at IS NULL OR expires_at > ?', Time.current) }
  scope :revoked, -> { where.not(revoked_at: nil) }
  scope :expired, -> { where(revoked_at: nil).where('expires_at IS NOT NULL AND expires_at <= ?', Time.current) }

  class << self
    def available_scope_groups
      CE_SCOPE_GROUPS.transform_values(&:dup)
    end

    def available_scopes
      available_scope_groups.values.flatten.uniq
    end

    def digest(raw_token)
      Digest::SHA256.hexdigest(raw_token.to_s)
    end

    def generate_raw_token
      "#{TOKEN_PREFIX}#{SecureRandom.hex(20)}"
    end

    def issue!(user:, name:, scopes:, expires_at: nil, legacy: false, description: nil)
      raw_token = generate_raw_token
      token = ActiveRecord::Base.transaction do
        User.lock.find(user.id) if user&.persisted?
        create!(
          user: user,
          name: name,
          description: description.presence,
          token_prefix: raw_token[0, DISPLAY_PREFIX_LENGTH],
          token_digest: digest(raw_token),
          scopes: Array(scopes).map(&:to_s).uniq,
          expires_at: expires_at,
          legacy: legacy
        )
      end
      [token, raw_token]
    end

    def authenticate(raw_token, required_scope: nil)
      return AuthResult.new(status: :unauthorized, token: nil, user: nil) if raw_token.blank?

      token = includes(:user).find_by(token_digest: digest(raw_token))
      if token.nil? || token.user.nil? || !token.active? || !token.user.active_for_authentication?
        return AuthResult.new(status: :unauthorized, token: nil, user: nil)
      end

      unless token.user.respond_to?(:developer_capability?) && token.user.developer_capability?
        if token.user.respond_to?(:invalidate_personal_access_tokens_without_developer_capability!)
          token.user.invalidate_personal_access_tokens_without_developer_capability!
        end
        return AuthResult.new(status: :unauthorized, token: nil, user: nil)
      end

      if required_scope.present? && !token.allows_scope?(required_scope)
        return AuthResult.new(status: :forbidden, token: token, user: token.user)
      end

      token.touch_last_used_at!
      AuthResult.new(status: :ok, token: token, user: token.user)
    end
  end

  def revoked?
    revoked_at.present?
  end

  def expired?
    expires_at.present? && expires_at <= Time.current
  end

  def active?
    !revoked? && !expired?
  end

  def expiring_soon?
    active? && expires_at.present? && expires_at <= 7.days.from_now
  end

  def allows_scope?(required_scope)
    token_scopes = Array(scopes).map(&:to_s)
    required = required_scope.to_s
    surface = required.split(':').first

    token_scopes.include?(required) || token_scopes.include?("#{surface}:*")
  end

  def touch_last_used_at!(now = Time.current)
    return if last_used_at.present? && last_used_at > now - LAST_USED_THROTTLE

    update_column(:last_used_at, now)
  end

  def revoke!
    update!(revoked_at: Time.current)
  end

  def regenerate!
    unless active?
      errors.add(:base, I18n.t('devise.registrations.developer.messages.cannot_regenerate_inactive'))
      raise ActiveRecord::RecordInvalid, self
    end

    raw_token = self.class.generate_raw_token
    update!(
      token_prefix: raw_token[0, DISPLAY_PREFIX_LENGTH],
      token_digest: self.class.digest(raw_token)
    )
    raw_token
  end

  # Extension seams for optional application-level token scoping.
  def app_scoped?
    false
  end

  def allows_app?(_app)
    true
  end

  def permitted_app_ids
    nil
  end

  private

  def scopes_must_be_non_empty_array
    return if scopes.is_a?(Array) && scopes.any?(&:present?)

    errors.add(:scopes, :blank)
  end
end
