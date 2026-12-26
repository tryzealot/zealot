# frozen_string_literal: true

class GraphqlController < ApplicationController
  skip_before_action :authenticate_tenant_user!
  skip_before_action :verify_authenticity_token, only: :execute
  prepend_before_action :validate_bearer_token!

  def execute
    variables = prepare_variables(params[:variables])
    query = params[:query]
    operation_name = params[:operationName]
    context = {
      current_user: current_user,
      current_org: current_org,
    }
    result = ZealotSchema.execute(query, variables: variables, context: context, operation_name: operation_name)
    render json: result
  rescue StandardError => e
    raise e unless Rails.env.development?
    handle_error_in_development(e)
  end

  private

  # Validate Bearer token is present and valid
  def validate_bearer_token!
    return if validated_token.present?

    render json: { errors: [{ message: 'Unauthorized' }] }, status: :unauthorized
  end

  # Handle variables in form data, JSON body, or a blank value
  def prepare_variables(variables_param)
    case variables_param
    when String
      if variables_param.present?
        JSON.parse(variables_param) || {}
      else
        {}
      end
    when Hash
      variables_param
    when ActionController::Parameters
      variables_param.to_unsafe_hash # GraphQL-Ruby will validate name and type of incoming variables.
    when nil
      {}
    else
      raise ArgumentError, "Unexpected parameter: #{variables_param}"
    end
  end

  def handle_error_in_development(e)
    logger.error e.message
    logger.error e.backtrace.join("\n")

    render json: { errors: [{ message: e.message, backtrace: e.backtrace }], data: {} }, status: 500
  end

  def current_user
    @current_user ||= validated_token
  end

  def validated_token
    auth_value = request.authorization
    return unless auth_value&.downcase&.start_with?('bearer')

    token = auth_value.split(' ').last
    return if token.blank?

    User.find_by(token: token)
  end
end
