# frozen_string_literal: true

module Api::PersonalAccessTokenSerializable
  extend ActiveSupport::Concern

  private

  def personal_access_token_json(token, include_detail: false, raw_token: nil)
    payload = {
      id: token.id,
      name: token.name,
      description: token.description,
      token_prefix: token.token_prefix,
      scopes: Array(token.scopes).map(&:to_s),
      status: token_status(token),
      legacy: token.legacy?,
      expires_at: token.expires_at,
      last_used_at: token.last_used_at,
      revoked_at: token.revoked_at,
      created_at: token.created_at,
      updated_at: token.updated_at
    }
    payload[:token] = raw_token if raw_token.present?
    payload[:associated_access] = personal_access_token_associated_access(token) if include_detail
    payload
  end

  def token_status(token)
    return 'revoked' if token.revoked?
    return 'expired' if token.expired?
    return 'expiring_soon' if token.expiring_soon?

    'active'
  end
end
