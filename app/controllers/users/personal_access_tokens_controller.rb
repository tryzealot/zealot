# frozen_string_literal: true

class Users::PersonalAccessTokensController < ApplicationController
  DEFAULT_EXPIRATION_PRESET = '90'
  EXPIRATION_PRESET_DAYS = {
    '7' => 7,
    '30' => 30,
    '60' => 60,
    '90' => 90,
    '365' => 365
  }.freeze

  before_action :authenticate_user!
  before_action :require_developer_capability!
  before_action :set_token, only: %i[show edit update regenerate revoke destroy]

  def show
    @created_personal_access_token = flash[:created_personal_access_token]
    flash.delete(:created_personal_access_token)
  end

  def edit
    return redirect_inactive_token unless @token.active?

    @selected_scope_groups = selected_scope_groups_for(@token)
    prepare_token_edit_form(@token)
  end

  def update
    return redirect_inactive_token unless @token.active?

    @selected_scope_groups = Array(update_token_params[:scope_groups]).map(&:to_s).reject(&:blank?)
    resolved_scopes = resolve_scopes(@selected_scope_groups)
    prepare_token_edit_form(@token)

    ActiveRecord::Base.transaction do
      @token.update!(
        description: update_token_params[:description].presence,
        scopes: resolved_scopes
      )
      after_personal_access_token_updated(@token)
    end

    redirect_to users_personal_access_token_path(@token),
                notice: t('devise.registrations.developer.messages.updated', name: @token.name)
  rescue ActiveRecord::RecordInvalid => e
    if e.record != @token
      @token.errors.add(:base, e.record.errors.full_messages.to_sentence)
    end
    render :edit, status: :unprocessable_content
  end

  def create
    prepare_form_state
    expires_at, expiration_error = resolve_expiration(@expiration_preset, @custom_expires_at)
    resolved_scopes = resolve_scopes(@selected_scope_groups)

    return render_expiration_error(resolved_scopes, expiration_error) if expiration_error.present?

    token, raw_token = issue_token_in_transaction(resolved_scopes, expires_at)
    flash[:created_personal_access_token] = { 'name' => token.name, 'token' => raw_token }
    redirect_to user_developer_path,
                notice: t('devise.registrations.developer.messages.created', name: token.name)
  rescue ActiveRecord::RecordInvalid => e
    assign_invalid_token(e.record)
    render_developer_with_errors
  end

  def regenerate
    unless @token.active?
      return redirect_to user_developer_path,
                         alert: t('devise.registrations.developer.messages.cannot_regenerate_inactive')
    end

    raw_token = @token.regenerate!
    flash[:created_personal_access_token] = { 'name' => @token.name, 'token' => raw_token }
    redirect_to user_developer_path,
                notice: t('devise.registrations.developer.messages.regenerated', name: @token.name)
  end

  def revoke
    @token.revoke!
    redirect_to user_developer_path,
                notice: t('devise.registrations.developer.messages.revoked', name: @token.name)
  end

  def destroy
    if @token.active?
      return redirect_to user_developer_path,
                         alert: t('devise.registrations.developer.messages.cannot_delete_active')
    end

    name = @token.name
    @token.destroy!
    redirect_to user_developer_path,
                notice: t('devise.registrations.developer.messages.deleted', name: name)
  end

  protected

  # Extension hook invoked inside the token creation transaction immediately
  # after `PersonalAccessToken.issue!`. Engines may prepend a module overriding
  # this method to persist additional token constraints and raise
  # `ActiveRecord::RecordInvalid` to roll back creation on validation errors.
  def after_personal_access_token_issued(_token)
    nil
  end

  # Extension hook invoked when preparing or re-rendering the token edit form.
  # Engines may prepend a module to populate extension form state from `token`
  # and submitted params.
  def prepare_token_edit_form(_token)
    nil
  end

  # Extension hook invoked inside the token update transaction immediately
  # after `@token.update!`. Engines may prepend a module overriding this method
  # to persist additional token constraints and raise
  # `ActiveRecord::RecordInvalid` to roll back the update on validation errors.
  def after_personal_access_token_updated(_token)
    nil
  end

  private

  def require_developer_capability!
    raise ActiveRecord::RecordNotFound unless current_user&.developer_capability?
  end

  def set_token
    @token = current_user.personal_access_tokens.find(params[:id])
  end

  def token_params
    params.fetch(:personal_access_token, {}).permit(
      :name, :description, :expiration_preset, :custom_expires_at, scope_groups: []
    )
  end

  def update_token_params
    params.fetch(:personal_access_token, {}).permit(:description, scope_groups: [])
  end

  def redirect_inactive_token
    redirect_to users_personal_access_token_path(@token),
                alert: t('devise.registrations.developer.messages.cannot_edit_inactive')
  end

  def selected_scope_groups_for(token)
    token_scopes = Array(token.scopes).map(&:to_s)
    PersonalAccessToken.available_scope_groups.each_with_object([]) do |(group, group_scopes), selected|
      group_name = group.to_s
      if token_scopes.include?("#{group_name}:*") || (Array(group_scopes) & token_scopes).any?
        selected << group_name
      end
    end
  end

  def prepare_form_state
    @expiration_preset = token_params[:expiration_preset].presence || DEFAULT_EXPIRATION_PRESET
    @custom_expires_at = token_params[:custom_expires_at].presence
    @selected_scope_groups = Array(token_params[:scope_groups]).map(&:to_s).reject(&:blank?)
  end

  def issue_token_in_transaction(resolved_scopes, expires_at)
    token = nil
    raw_token = nil

    ActiveRecord::Base.transaction do
      token, raw_token = PersonalAccessToken.issue!(
        user: current_user,
        name: token_params[:name],
        description: token_params[:description],
        scopes: resolved_scopes,
        expires_at: expires_at
      )
      after_personal_access_token_issued(token)
    end

    [token, raw_token]
  end

  def render_expiration_error(resolved_scopes, expiration_error)
    @personal_access_token = current_user.personal_access_tokens.new(
      name: token_params[:name],
      description: token_params[:description],
      scopes: resolved_scopes
    )
    @personal_access_token.valid?
    @personal_access_token.errors.add(:expires_at, expiration_error)
    render_developer_with_errors
  end

  def assign_invalid_token(record)
    if record.is_a?(PersonalAccessToken)
      @personal_access_token = record
    else
      @personal_access_token = current_user.personal_access_tokens.new(
        name: token_params[:name],
        description: token_params[:description]
      )
      @personal_access_token.errors.add(:base, record.errors.full_messages.to_sentence)
    end
  end

  def resolve_scopes(selected_groups)
    available = PersonalAccessToken.available_scope_groups
    selected_groups.flat_map { |group| available[group] }.compact.uniq
  end

  def resolve_expiration(preset, custom_value)
    return [nil, nil] if preset == 'never'
    return [EXPIRATION_PRESET_DAYS[preset].days.from_now, nil] if EXPIRATION_PRESET_DAYS.key?(preset)

    if preset == 'custom'
      return [nil, t('devise.registrations.developer.errors.custom_expiration_required')] if custom_value.blank?

      parsed_date = parse_custom_date(custom_value)
      return [nil, t('devise.registrations.developer.errors.custom_expiration_invalid')] if parsed_date.nil?

      expires_at = Time.zone.local(parsed_date.year, parsed_date.month, parsed_date.day).end_of_day
      return [nil, t('devise.registrations.developer.errors.custom_expiration_in_past')] if expires_at <= Time.current

      return [expires_at, nil]
    end

    [nil, t('devise.registrations.developer.errors.expiration_preset_invalid')]
  end

  def parse_custom_date(value)
    Date.iso8601(value.to_s)
  rescue ArgumentError
    nil
  end

  def render_developer_with_errors
    @personal_access_tokens = current_user.personal_access_tokens.order(created_at: :desc)
    render 'devise/registrations/developer', status: :unprocessable_content
  end
end
