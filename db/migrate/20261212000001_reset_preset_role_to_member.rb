# frozen_string_literal: true

# `preset_role` is now fixed to `member`: a new user can never be seeded as a
# developer (legacy-only) or an admin. Reset any stored privileged value so an
# existing install cannot keep assigning it through the setting cache.
class ResetPresetRoleToMember < ActiveRecord::Migration[8.1]
  def up
    return unless table_exists?(:settings)

    execute <<~SQL.squish
      UPDATE settings
      SET value = #{connection.quote('member'.to_yaml)}, updated_at = NOW()
      WHERE var = 'preset_role'
    SQL

    Setting.clear_cache if defined?(Setting) && Setting.respond_to?(:clear_cache)
  end

  def down
    raise ActiveRecord::IrreversibleMigration, 'preset_role reset is a one-way data migration'
  end
end
