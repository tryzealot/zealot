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
      current_api_token: @current_api_token
    }
    result = ZealotSchema.execute(query, variables: variables, context: context, operation_name: operation_name)
    render json: result
  rescue StandardError => e
    raise e unless Rails.env.development?
    handle_error_in_development(e)
  end

  private

  # Validate Bearer token is present, valid, and carries the required GraphQL scope
  def validate_bearer_token!
    result = PersonalAccessToken.authenticate(
      extract_bearer_token,
      required_scope: required_graphql_scope
    )

    if result.unauthorized?
      render json: { errors: [{ message: 'Unauthorized' }] }, status: :unauthorized
      return
    end

    if result.forbidden?
      render json: { errors: [{ message: 'Forbidden' }] }, status: :forbidden
      return
    end

    @current_user = result.user
    @current_api_token = result.token
    Current.user = @current_user
    Current.api_token = @current_api_token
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
    @current_user
  end

  def extract_bearer_token
    auth_value = request.authorization.to_s
    return unless auth_value.match?(/\ABearer\s+/i)

    auth_value.sub(/\ABearer\s+/i, '').strip.presence
  end

  def required_graphql_scope
    query = params[:query].to_s
    return 'graphql:read' if query.blank?

    document = GraphQL.parse(query)
    operations = document.definitions.grep(GraphQL::Language::Nodes::OperationDefinition)
    target_ops = if params[:operationName].present?
                   operations.select { |op| op.name == params[:operationName] }
                 else
                   operations
                 end

    target_ops.any? { |op| op.operation_type == 'mutation' } ? 'graphql:write' : 'graphql:read'
  rescue GraphQL::ParseError
    'graphql:read'
  end
end
