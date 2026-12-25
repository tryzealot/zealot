# frozen_string_literal: true

namespace :zealot do
  namespace :permissions do
    desc 'Zealot | Permissions | Backfill CE global developers into app grants (DRY_RUN=1 preview)'
    task backfill: :environment do
      result = GlobalDeveloperAppGrantBackfill.new.call(dry_run: ENV['DRY_RUN'] == '1')
      puts result.summary
    end

    desc 'Zealot | Permissions | Fail when any legacy global developer remains (run after the backfill)'
    task check: :environment do
      remaining = User.developers.count
      puts "global_developers=#{remaining} developer_grants=#{Collaborator.developer.count} apps=#{App.count}"
      exit 1 if remaining.positive?
    end

    # Runs on every boot from zealot:upgrade. It is a no-op once no legacy
    # developer remains, and it never blocks the boot: authorization already
    # treats a legacy developer as a member, so an unrun backfill degrades
    # safely to read-only and the next start retries it.
    task backfill_on_upgrade: :environment do
      next if %w[off false 0].include?(ENV['ZEALOT_LEGACY_DEVELOPER_BACKFILL'].to_s.strip.downcase)

      begin
        result = GlobalDeveloperAppGrantBackfill.new.call
        puts "[Zealot] Legacy developer grants: #{result.summary}"
      rescue StandardError => e
        warn "[Zealot] Legacy developer grant backfill skipped: #{e.class}: #{e.message}"
      end
    end
  end
end
