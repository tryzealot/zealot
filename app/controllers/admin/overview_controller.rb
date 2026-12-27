# frozen_string_literal: true

class Admin::OverviewController < ApplicationController
  def index
    @title = t('admin.overview.title')
    @stats = {
      users: User.count,
      apps: App.count,
      releases: Release.count,
      backups: Backup.count,
      active_jobs: active_jobs_count
    }
    @runtime = {
      zealot_version: Setting.version_info(suffix: true),
      ruby_version: RUBY_VERSION,
      rails_version: Rails.version,
      environment: Rails.env,
      booted_at: Rails.application.config.booted_at.in_time_zone(current_user.timezone)
    }
  end

  private

  def active_jobs_count
    GoodJob::Job.unfinished.count
  rescue StandardError
    0
  end
end
