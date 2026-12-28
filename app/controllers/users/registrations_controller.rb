# frozen_string_literal: true

class Users::RegistrationsController < Devise::RegistrationsController
  ACCOUNT_SECTION_TEMPLATES = {
    'profile' => :edit,
    'appearance' => :appearance,
    'security' => :security
  }.freeze

  prepend_before_action :authenticate_scope!, only: %i[edit appearance security developer update destroy]
  before_action :require_developer_capability!, only: :developer
  before_action :ensure_registrations_enabled, only: %i[new create]

  def appearance
    render :appearance
  end

  def security
    render :security
  end

  def developer
    @created_personal_access_token = flash[:created_personal_access_token]
    flash.delete(:created_personal_access_token)
    @personal_access_tokens = current_user.personal_access_tokens.order(created_at: :desc)
    @personal_access_token = current_user.personal_access_tokens.new
    @selected_scope_groups = []
    @expiration_preset = Users::PersonalAccessTokensController::DEFAULT_EXPIRATION_PRESET
    @custom_expires_at = nil
    render :developer
  end

  def update
    self.resource = resource_class.to_adapter.get!(send(:"current_#{resource_name}").to_key)
    prev_unconfirmed_email = resource.unconfirmed_email if resource.respond_to?(:unconfirmed_email)

    resource_updated = update_resource(resource, account_update_params)
    yield resource if block_given?
    if resource_updated
      set_flash_message_for_update(resource, prev_unconfirmed_email)
      bypass_sign_in resource, scope: resource_name if sign_in_after_change_password?

      respond_with resource, location: after_update_path_for(resource)
    else
      clean_up_passwords resource
      set_minimum_password_length
      render account_section_template, status: :unprocessable_content
    end
  end

  protected

  def update_resource(resource, params)
    return super if self.params[:section].to_s == 'security'

    unless params[:current_password].blank? && params[:password].blank? && params[:password_confirmation].blank?
      return super
    end

    params.delete(:current_password)
    resource.update_without_password(params)
  end

  def after_update_path_for(_resource)
    return new_session_path(resource_name) unless sign_in_after_change_password?

    case params[:section].to_s
    when 'appearance'
      user_appearance_path
    when 'security'
      user_security_path
    else
      edit_user_registration_path
    end
  end

  private

  def account_section_template
    ACCOUNT_SECTION_TEMPLATES.fetch(params[:section].to_s, :edit)
  end

  def require_developer_capability!
    raise ActiveRecord::RecordNotFound unless current_user&.developer_capability?
  end

  def ensure_registrations_enabled
    return if Setting.registrations_enabled

    redirect_to new_user_session_path
  end
end
