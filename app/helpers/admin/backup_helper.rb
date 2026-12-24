# frozen_string_literal: true

module Admin::BackupHelper
  def all_apps
    App.all_names
  end

  def schedule_to_human(schedule)
    parse_schedule(schedule).to_cron_s
  end

  def next_schedule_time(schedule)
    Time.zone.at(parse_schedule(schedule).next_time.to_i)
  end

  def next_schedule_to_human(schedule)
    distance_of_time_in_words_to_now(next_schedule_time(schedule))
  end

  def explan_scopes(backup)
    [].tap do |obj|
      obj << t('admin.backups.index.database') if backup.enabled_database?
      if count = backup.enabled_apps.count
        obj << t('admin.backups.index.app', count: count)
      end
    end.join(' | ')
  end

  def job_icon(status)
    case status
    when :discarded, :retried
      tag.i(class: 'fa-solid fa-exclamation-circle text-error mr-1')
    when :succeeded
      tag.i(class: 'fa-solid fa-check-circle text-success mr-1')
    else
      # :scheduled, :running
      tag.div(
        tag.span('Processing', class: 'visually-hidden'), 
        class: 'd-loading d-loading-bars d-loading-sm text-primary mr-1'
      )
    end
  end

  def job_stage(stage)
    I18n.t(stage, scope: 'admin.backups.show.steps', default: stage.to_s.humanize)
  end

  def job_progress(status)
    progress = status[:progress].to_f
    total = status[:total].to_f
    total = 100 if total <= 0

    number_to_percentage(progress / total * 100, precision: 0)
  end

  def job_elapsed_time(job)
    return if job.job.performed_at.blank?

    distance_of_time_in_words_to_now(job.job.performed_at)
  end

  private

  def parse_schedule(value)
    Fugit.parse(value)
  end
end
