# frozen_string_literal: true

class User < ApplicationRecord
  PROVIDERS ||= %i[feishu gitlab google_oauth2 ldap openid_connect github gitea].freeze

  include UserSettings
  include UserRoles
  include Zealot::UserOrganization

  extend UserOmniauth
  devise :database_authenticatable, :registerable, :confirmable, :rememberable, :trackable, 
         :validatable, :recoverable, :lockable, :magic_link_authenticatable, 
         :omniauthable, omniauth_providers: PROVIDERS

  enum :role, %i[member developer admin]
  enum :locale, enum_roles
  enum :appearance, enum_appearances
  enum :timezone, enum_timezones

  attr_writer :system_admin, :allow_demo_reset_destroy

  has_many :collaborators, dependent: :destroy
  has_many :apps, through: :collaborators
  has_many :metadatum, dependent: :destroy
  has_many :providers, class_name: 'UserProvider', dependent: :destroy
  has_many :personal_access_tokens, dependent: :destroy

  scope :avaiables, -> (id) { where.not(id: id) }

  # Demo mode deliberately clears every account, including the last System
  # Admin that normal deletion protects. Keep the bypass explicit in one
  # method so no ordinary destroy path can opt out by accident.
  def self.destroy_all_for_demo_reset!
    transaction do
      find_each do |user|
        user.allow_demo_reset_destroy = true
        user.destroy!
      end
    end
  end

  validates :username, presence: true
  validates :email, presence: true
  validate :developer_role_is_legacy, if: :will_save_change_to_role?
  validate :cannot_demote_last_system_admin, if: :will_save_change_to_role?
  before_destroy :cannot_destroy_last_system_admin
  before_validation :apply_system_admin, if: -> { !@system_admin.nil? }

  after_initialize :set_default_role, if: :new_record?
  after_initialize :set_user_default_settings, if: :new_record?
  after_initialize :generate_user_token, if: :new_record?
  after_update :invalidate_personal_access_tokens_without_developer_capability!, if: :saved_change_to_role?

  # Virtual attribute for the /admin/users System Admin toggle. The API keeps
  # using `role`; the form maps the checkbox onto admin/member.
  def system_admin
    return @system_admin unless @system_admin.nil?

    admin?
  end

  def last_system_admin?
    return false unless persisted?
    return false unless role_in_database == 'admin'

    self.class.admins.where.not(id: id).none?
  end

  # The global role as the product exposes it: a legacy developer is a member.
  # The stored enum value is retained for Pro backfill/downgrade.
  def normalized_role
    developer? ? 'member' : role
  end

  # Account-wide eligibility for Developer settings and Personal Access Tokens.
  # System Admin always qualifies; a `developer`/`admin` collaborator grant or
  # owner flag on any existing app qualifies (archived apps still count).
  # A `Pro` extension adds licensed organization roles.
  def developer_capability?
    return true if admin?

    collaborators.where(owner: true)
                 .or(collaborators.where(role: %i[developer admin]))
                 .exists?
  end

  # Losing Developer capability permanently invalidates every existing token
  # (including Legacy Tokens); restoring the capability must not revive them.
  def invalidate_personal_access_tokens_without_developer_capability!
    ActiveRecord::Base.transaction do
      locked_user = self.class.lock.find_by(id: id)
      return if locked_user.nil? || locked_user.developer_capability?

      locked_user.personal_access_tokens.where(revoked_at: nil).update_all(revoked_at: Time.current)
    end
  end

  def create_app(**params)
    role_params = params.delete(:roles) || {}
    owner = params.delete(:owner) || false
    role = params.delete(:role) || Collaborator.roles[:member]

    ActiveRecord::Base.transaction do
      app = App.create(params)

      role_params[:user] = self
      role_params[:app] = app
      if owner
        role_params[:role] = Collaborator.roles[:admin]
        role_params[:owner] = true
      else
        role_params[:role] = role
        role_params[:owner] = false
      end

      Collaborator.create(role_params)

      app
    end
  end

  private

  def set_default_role
    self.role ||= :member
  end

  def apply_system_admin
    desired_admin = ActiveModel::Type::Boolean.new.cast(@system_admin)
    return if desired_admin == admin?

    # A legacy global developer stays stored until the separate app-grant
    # backfill or an explicit promotion. The read paths normalize it to member;
    # this form must not consume the legacy value on an unrelated save.
    self.role = desired_admin ? :admin : :member
  end

  def developer_role_is_legacy
    return unless developer?

    errors.add(:role, :legacy_developer)
  end

  def cannot_demote_last_system_admin
    return if admin?
    return unless last_system_admin?

    errors.add(:role, :last_system_admin)
  end

  def cannot_destroy_last_system_admin
    return if @allow_demo_reset_destroy
    return unless last_system_admin?

    errors.add(:base, :last_system_admin)
    throw(:abort)
  end

  def set_user_default_settings
    self.locale ||= Setting.site_locale
    self.appearance ||= Setting.site_appearance
    self.timezone ||= Setting.site_timezone
  end

  def generate_user_token
    self.token = Digest::MD5.hexdigest(SecureRandom.uuid)
  end
end
