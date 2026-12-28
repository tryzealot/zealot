# frozen_string_literal: true

class Api::Users::MeTokensController < Api::BaseController
  include Api::PersonalAccessTokenSerializable

  DEFAULT_EXPIRATION_PRESET = Users::PersonalAccessTokensController::DEFAULT_EXPIRATION_PRESET
  EXPIRATION_PRESET_DAYS = Users::PersonalAccessTokensController::EXPIRATION_PRESET_DAYS
  IMMUTABLE_UPDATE_KEYS = %w[
    name
    token
    token_prefix
    token_digest
    expires_at
    expiration_preset
    custom_expires_at
    legacy
    revoked_at
    user_id
  ].freeze

  before_action :validate_user_token
  before_action :require_developer_capability!
  before_action :set_token, only: %i[show update regenerate revoke destroy]

  # GET /api/users/me/tokens
  def index
    authorize PersonalAccessToken
    tokens = current_user.personal_access_tokens.order(created_at: :desc)
    render json: tokens.map { |token| personal_access_token_json(token) }
  end

  # GET /api/users/me/tokens/:id
  def show
    render json: personal_access_token_json(@token, include_detail: true)
  end

  # POST /api/users/me/tokens
  def create
    authorize PersonalAccessToken
    payload = token_payload
    resolved_scopes, scope_error = resolve_requested_scopes(payload)
    expires_at, expiration_error = resolve_requested_expiration(payload)

    if scope_error.present? || expiration_error.present?
      invalid = current_user.personal_access_tokens.new(name: payload[:name], description: payload[:description])
      invalid.errors.add(:scopes, scope_error) if scope_error.present?
      invalid.errors.add(:expires_at, expiration_error) if expiration_error.present?
      raise ActiveRecord::RecordInvalid, invalid
    end

    token, raw_token = issue_token_in_transaction(payload, resolved_scopes, expires_at)
    render json: personal_access_token_json(token, raw_token: raw_token), status: :created
  end

  # PATCH/PUT /api/users/me/tokens/:id
  def update
    unless @token.active?
      @token.errors.add(:base, t('devise.registrations.developer.messages.cannot_edit_inactive'))
      raise ActiveRecord::RecordInvalid, @token
    end

    source = update_param_source
    tampered_keys = IMMUTABLE_UPDATE_KEYS & source.keys.map(&:to_s)
    if tampered_keys.any?
      @token.errors.add(:base, "immutable fields cannot be modified: #{tampered_keys.join(', ')}")
      raise ActiveRecord::RecordInvalid, @token
    end

    attrs = {}
    attrs[:description] = source[:description].presence if source.key?(:description)

    if source.key?(:scopes) || source.key?(:scope_groups)
      resolved_scopes, scope_error = resolve_requested_scopes(source.permit(scopes: [], scope_groups: []))
      if scope_error.present?
        @token.errors.add(:scopes, scope_error)
        raise ActiveRecord::RecordInvalid, @token
      end
      attrs[:scopes] = resolved_scopes
    end

    ActiveRecord::Base.transaction do
      @token.update!(attrs) if attrs.any?
      after_personal_access_token_updated(@token)
    end

    render json: personal_access_token_json(@token)
  end

  # POST /api/users/me/tokens/:id/regenerate
  def regenerate
    raw_token = @token.regenerate!
    render json: personal_access_token_json(@token, raw_token: raw_token)
  end

  # POST /api/users/me/tokens/:id/revoke
  def revoke
    @token.revoke!
    render json: personal_access_token_json(@token)
  end

  # DELETE /api/users/me/tokens/:id
  def destroy
    if @token.active?
      @token.errors.add(:base, t('devise.registrations.developer.messages.cannot_delete_active'))
      raise ActiveRecord::RecordInvalid, @token
    end

    @token.destroy!
    render json: { message: 'OK' }
  end

  protected

  # Extension hook invoked inside the token creation transaction immediately
  # after `PersonalAccessToken.issue!`. Engines may prepend a module overriding
  # this method to persist additional token constraints and raise
  # `ActiveRecord::RecordInvalid` to roll back creation on validation errors.
  def after_personal_access_token_issued(_token)
    nil
  end

  # Extension hook invoked inside the token update transaction immediately
  # after `@token.update!`. Engines may prepend a module overriding this method
  # to persist additional token constraints and raise
  # `ActiveRecord::RecordInvalid` to roll back the update on validation errors.
  def after_personal_access_token_updated(_token)
    nil
  end

  # Extension seam for associated application access metadata on `show`.
  # Engines may prepend a module to return app-scoped organization/app details.
  def personal_access_token_associated_access(token)
    {
      mode: 'all',
      accessible_apps_count: accessible_apps_count_for(token.user)
    }
  end

  private

  def require_developer_capability!
    raise ActiveRecord::RecordNotFound unless current_user&.developer_capability?
  end

  def set_token
    @token = current_user.personal_access_tokens.find(params[:id])
    authorize @token
  end

  def accessible_apps_count_for(user)
    return 0 if user.blank?
    return App.active.count if user.admin?

    App.active.joins(:collaborators).where(collaborators: { user_id: user.id }).distinct.count
  end

  def token_payload
    update_param_source.permit(
      :name, :description, :expires_at, :expiration_preset, :custom_expires_at,
      scopes: [], scope_groups: []
    )
  end

  def update_param_source
    nested = params[:personal_access_token]
    nested.is_a?(ActionController::Parameters) ? nested : params
  end

  def issue_token_in_transaction(payload, resolved_scopes, expires_at)
    token = nil
    raw_token = nil

    ActiveRecord::Base.transaction do
      token, raw_token = PersonalAccessToken.issue!(
        user: current_user,
        name: payload[:name],
        description: payload[:description],
        scopes: resolved_scopes,
        expires_at: expires_at
      )
      after_personal_access_token_issued(token)
    end

    [token, raw_token]
  end

  def resolve_requested_scopes(payload)
    available_groups = PersonalAccessToken.available_scope_groups
    available_scopes = PersonalAccessToken.available_scopes

    if payload.key?(:scopes)
      requested = Array(payload[:scopes]).map(&:to_s).reject(&:blank?).uniq
      unknown = requested - available_scopes
      return [nil, "contains unsupported scopes: #{unknown.join(', ')}"] if unknown.any?

      return [requested, nil]
    end

    if payload.key?(:scope_groups)
      groups = Array(payload[:scope_groups]).map(&:to_s).reject(&:blank?).uniq
      unknown = groups - available_groups.keys.map(&:to_s)
      return [nil, "contains unsupported scope groups: #{unknown.join(', ')}"] if unknown.any?

      return [groups.flat_map { |group| available_groups[group] }.compact.uniq, nil]
    end

    [[], nil]
  end

  def resolve_requested_expiration(payload)
    if payload.key?(:expires_at)
      raw_expires_at = payload[:expires_at]
      return [nil, nil] if raw_expires_at.blank?

      parsed = parse_timestamp_or_date(raw_expires_at)
      return [nil, t('devise.registrations.developer.errors.custom_expiration_invalid')] if parsed.nil?
      return [nil, t('devise.registrations.developer.errors.custom_expiration_in_past')] if parsed <= Time.current

      return [parsed, nil]
    end

    preset = payload[:expiration_preset].presence || DEFAULT_EXPIRATION_PRESET
    return [nil, nil] if preset == 'never'
    return [EXPIRATION_PRESET_DAYS[preset].days.from_now, nil] if EXPIRATION_PRESET_DAYS.key?(preset)

    if preset == 'custom'
      custom_value = payload[:custom_expires_at].presence
      return [nil, t('devise.registrations.developer.errors.custom_expiration_required')] if custom_value.blank?

      parsed_date = parse_custom_date(custom_value)
      return [nil, t('devise.registrations.developer.errors.custom_expiration_invalid')] if parsed_date.nil?

      expires_at = Time.zone.local(parsed_date.year, parsed_date.month, parsed_date.day).end_of_day
      return [nil, t('devise.registrations.developer.errors.custom_expiration_in_past')] if expires_at <= Time.current

      return [expires_at, nil]
    end

    [nil, t('devise.registrations.developer.errors.expiration_preset_invalid')]
  end

  def parse_timestamp_or_date(value)
    str = value.to_s.strip
    if str.match?(/\A\d{4}-\d{2}-\d{2}\z/)
      date = parse_custom_date(str)
      return nil if date.nil?

      return Time.zone.local(date.year, date.month, date.day).end_of_day
    end

    Time.zone.parse(str)
  rescue ArgumentError
    nil
  end

  def parse_custom_date(value)
    Date.iso8601(value.to_s)
  rescue ArgumentError
    nil
  end
end
