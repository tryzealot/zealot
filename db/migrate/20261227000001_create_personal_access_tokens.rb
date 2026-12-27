# frozen_string_literal: true

require 'digest'

class CreatePersonalAccessTokens < ActiveRecord::Migration[8.0]
  LEGACY_SCOPES = %w[api:read api:write graphql:read graphql:write mcp:read].freeze

  class MigrationUser < ActiveRecord::Base
    self.table_name = 'users'
  end

  class MigrationPersonalAccessToken < ActiveRecord::Base
    self.table_name = 'personal_access_tokens'
  end

  def up
    create_table :personal_access_tokens do |t|
      t.references :user, null: false, foreign_key: true, index: true
      t.string :name, null: false
      t.text :description
      t.string :token_prefix, null: false
      t.string :token_digest, null: false
      t.jsonb :scopes, null: false, default: []
      t.datetime :expires_at
      t.datetime :last_used_at
      t.datetime :revoked_at
      t.boolean :legacy, null: false, default: false

      t.timestamps
    end

    add_index :personal_access_tokens, :token_digest, unique: true
    add_index :personal_access_tokens, %i[user_id revoked_at]

    backfill_legacy_tokens
  end

  def down
    drop_table :personal_access_tokens
  end

  def backfill_legacy_tokens
    now = Time.current

    MigrationUser.where.not(token: [nil, '']).find_each do |user|
      raw_token = user.token.to_s.strip
      next if raw_token.empty?

      digest = Digest::SHA256.hexdigest(raw_token)
      next if MigrationPersonalAccessToken.exists?(token_digest: digest)

      MigrationPersonalAccessToken.create!(
        user_id: user.id,
        name: 'Legacy Token',
        token_prefix: raw_token[0, 6],
        token_digest: digest,
        scopes: LEGACY_SCOPES,
        expires_at: nil,
        legacy: true,
        created_at: now,
        updated_at: now
      )
    end
  end
end
