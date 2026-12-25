# frozen_string_literal: true

# One-time CE migration of legacy global-developer privileges into explicit app
# grants. Global developer was workspace-wide write; after #153 it is legacy-only
# and authorizes as member. This turns the old scope into per-app developer
# grants, then drops the global role.
#
# CE-only: an install with the Pro organization schema leaves legacy global
# developers to the Pro backfill/downgrade path instead.
class GlobalDeveloperAppGrantBackfill
  Result = Struct.new(:users, :created, :elevated, :unchanged, :dry_run, :skipped, keyword_init: true) do
    def self.empty(dry_run:, skipped: nil)
      new(users: 0, created: 0, elevated: 0, unchanged: 0, dry_run: dry_run, skipped: skipped)
    end

    def summary
      return "Skipped: #{skipped}" if skipped

      prefix = dry_run ? '[dry-run] ' : ''
      "#{prefix}users=#{users} created=#{created} elevated=#{elevated} unchanged=#{unchanged}"
    end
  end

  def call(dry_run: false)
    reason = skip_reason
    return Result.empty(dry_run: dry_run, skipped: reason) if reason

    result = Result.empty(dry_run: dry_run)

    User.developers.find_each do |user|
      result.users += 1

      App.find_each do |app|
        grant_developer_access(user, app, result, dry_run)
      end

      user.update_columns(role: :member, updated_at: Time.current) unless dry_run
    end

    result
  end

  private

  def grant_developer_access(user, app, result, dry_run)
    collaborator = Collaborator.find_by(app_id: app.id, user_id: user.id)

    # A pre-existing member row is elevated, not replaced: the legacy global
    # developer already had write on every app, and a single-role collaborator
    # row cannot represent both member and developer. Admin/owner/developer
    # rows and owner flags are left untouched.
    if collaborator.nil?
      result.created += 1
      app.collaborators.create!(user: user, role: :developer, owner: false) unless dry_run
    elsif collaborator.elevatable_to_developer?
      result.elevated += 1
      collaborator.update!(role: :developer) unless dry_run
    else
      result.unchanged += 1
    end
  end

  def skip_reason
    return unless pro_schema?

    'organization schema is present; use the Pro backfill/downgrade path'
  end

  def pro_schema?
    ActiveRecord::Base.connection.table_exists?(:organizations)
  rescue ActiveRecord::ActiveRecordError
    false
  end
end
