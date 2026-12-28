# frozen_string_literal: true

require 'swagger_helper'

RSpec.describe 'Personal Access Tokens API' do
  path '/users/me/tokens' do
    get 'List current user personal access tokens' do
      tags 'Personal Access Tokens'
      description 'List all personal access tokens owned by the authenticated developer user'
      operationId 'listMyPersonalAccessTokens'

      produces 'application/json'
      response 200, 'List of personal access tokens' do
        schema type: :array, items: { '$ref': '#/components/schemas/PersonalAccessToken' }
        run_test!
      end

      include_examples :unauthorized_response
      include_examples :not_found_response
    end

    post 'Create a personal access token' do
      tags 'Personal Access Tokens'
      description 'Create a new personal access token for the authenticated developer user'
      operationId 'createMyPersonalAccessToken'

      include_examples :request_body, '#/components/schemas/PersonalAccessTokenOptions'

      produces 'application/json'
      response 201, 'Created personal access token with one-time plaintext secret' do
        schema '$ref': '#/components/schemas/PersonalAccessTokenCreated'
        run_test!
      end

      include_examples :unauthorized_response
      include_examples :not_found_response
    end
  end

  path '/users/me/tokens/{id}' do
    get 'Get personal access token details' do
      tags 'Personal Access Tokens'
      description 'Get metadata and associated application access for a personal access token'
      operationId 'getMyPersonalAccessToken'

      include_examples :primary_key_parameter

      produces 'application/json'
      response 200, 'Personal access token details' do
        schema '$ref': '#/components/schemas/PersonalAccessTokenDetail'
        run_test!
      end

      include_examples :unauthorized_response
      include_examples :not_found_response
    end

    patch 'Update a personal access token' do
      tags 'Personal Access Tokens'
      description 'Update description or scopes of an active personal access token'
      operationId 'updateMyPersonalAccessToken'

      include_examples :primary_key_parameter
      include_examples :request_body, '#/components/schemas/PersonalAccessTokenUpdateOptions'

      produces 'application/json'
      response 200, 'Updated personal access token' do
        schema '$ref': '#/components/schemas/PersonalAccessToken'
        run_test!
      end

      include_examples :unauthorized_response
      include_examples :not_found_response
    end

    delete 'Delete a personal access token' do
      tags 'Personal Access Tokens'
      description 'Delete a revoked or expired personal access token'
      operationId 'deleteMyPersonalAccessToken'

      include_examples :primary_key_parameter

      produces 'application/json'
      response 200, 'Personal access token deleted' do
        schema type: :object, properties: { message: { type: :string, example: 'OK' } }
        run_test!
      end

      include_examples :unauthorized_response
      include_examples :not_found_response
    end
  end

  path '/users/me/tokens/{id}/regenerate' do
    post 'Regenerate a personal access token' do
      tags 'Personal Access Tokens'
      description 'Rotate the secret of an active personal access token and return the new plaintext token once'
      operationId 'regenerateMyPersonalAccessToken'

      include_examples :primary_key_parameter

      produces 'application/json'
      response 200, 'Regenerated personal access token with one-time plaintext secret' do
        schema '$ref': '#/components/schemas/PersonalAccessTokenCreated'
        run_test!
      end

      include_examples :unauthorized_response
      include_examples :not_found_response
    end
  end

  path '/users/me/tokens/{id}/revoke' do
    post 'Revoke a personal access token' do
      tags 'Personal Access Tokens'
      description 'Immediately revoke an active personal access token'
      operationId 'revokeMyPersonalAccessToken'

      include_examples :primary_key_parameter

      produces 'application/json'
      response 200, 'Revoked personal access token' do
        schema '$ref': '#/components/schemas/PersonalAccessToken'
        run_test!
      end

      include_examples :unauthorized_response
      include_examples :not_found_response
    end
  end

  path '/users/{user_id}/tokens' do
    get 'List a user personal access tokens (Admin)' do
      tags 'Personal Access Tokens'
      description 'List personal access token metadata for a specific user (System Admin only)'
      operationId 'listUserPersonalAccessTokens'

      include_examples :primary_key_parameter, :user_id

      produces 'application/json'
      response 200, 'List of user personal access tokens' do
        schema type: :array, items: { '$ref': '#/components/schemas/PersonalAccessToken' }
        run_test!
      end

      include_examples :unauthorized_response
      include_examples :not_found_response
    end
  end

  path '/users/{user_id}/tokens/{id}/revoke' do
    post 'Revoke a user personal access token (Admin)' do
      tags 'Personal Access Tokens'
      description 'Revoke an active personal access token belonging to a user (System Admin only)'
      operationId 'revokeUserPersonalAccessToken'

      include_examples :primary_key_parameter, :user_id
      include_examples :primary_key_parameter, :id

      produces 'application/json'
      response 200, 'Revoked personal access token' do
        schema '$ref': '#/components/schemas/PersonalAccessToken'
        run_test!
      end

      include_examples :unauthorized_response
      include_examples :not_found_response
    end
  end

  path '/users/{user_id}/tokens/{id}' do
    delete 'Delete a user personal access token (Admin)' do
      tags 'Personal Access Tokens'
      description 'Delete a revoked or expired personal access token belonging to a user (System Admin only)'
      operationId 'deleteUserPersonalAccessToken'

      include_examples :primary_key_parameter, :user_id
      include_examples :primary_key_parameter, :id

      produces 'application/json'
      response 200, 'Personal access token deleted' do
        schema type: :object, properties: { message: { type: :string, example: 'OK' } }
        run_test!
      end

      include_examples :unauthorized_response
      include_examples :not_found_response
    end
  end
end
