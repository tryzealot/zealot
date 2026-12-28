# frozen_string_literal: true

class Api::Users::TokensController < Api::BaseController
  include Api::PersonalAccessTokenSerializable

  before_action :validate_user_token
  before_action :set_user
  before_action :set_token, only: %i[revoke destroy]

  # GET /api/users/:user_id/tokens
  def index
    tokens = @user.personal_access_tokens.order(created_at: :desc)
    render json: tokens.map { |token| personal_access_token_json(token) }
  end

  # POST /api/users/:user_id/tokens/:id/revoke
  def revoke
    @token.revoke!
    render json: personal_access_token_json(@token)
  end

  # DELETE /api/users/:user_id/tokens/:id
  def destroy
    if @token.active?
      @token.errors.add(:base, t('devise.registrations.developer.messages.cannot_delete_active'))
      raise ActiveRecord::RecordInvalid, @token
    end

    @token.destroy!
    render json: { message: 'OK' }
  end

  private

  def set_user
    @user = User.find(params[:user_id])
    authorize @user, :update?
  end

  def set_token
    @token = @user.personal_access_tokens.find(params[:id])
  end
end
