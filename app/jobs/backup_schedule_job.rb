# frozen_string_literal: true

class BackupScheduleJob < ApplicationJob
  queue_as :schedule

  def perform(now = nil)
    tick = (now || scheduled_cron_at || Time.current).change(sec: 0)

    Backup.enabled_jobs.find_each do |backup|
      due_times = due_times_in_minute(backup, tick)
      next if due_times.empty?
      next if backup.performing_jobs.any?

      due_times.each do |due_time|
        enqueued = enqueue_backup(backup, tick, due_time)
        logger.warn("Backup job for #{backup.key} was not enqueued at #{due_time}") unless enqueued
      end
    end
  end

  private

  # Use the cron tick's scheduled time rather than the worker's start time so a
  # delayed execution crossing a minute/hour boundary still matches the backup's
  # schedule for that tick.
  def scheduled_cron_at
    return if job_id.blank?

    GoodJob::Job.where(active_job_id: job_id).pick(:cron_at)
  end

  # The scheduler runs once at second 0 of each minute. A backup may still use
  # a six-field cron with an explicit second (for example `30 * * * * *`), so
  # evaluate every occurrence inside that minute and defer occurrences after
  # the tick to their exact time. Minute-level schedules keep enqueueing
  # immediately as before.
  def due_times_in_minute(backup, tick)
    cron = Fugit.parse(backup.schedule)
    return [] unless cron.is_a?(Fugit::Cron)

    window_end = tick + 1.minute
    time = cron.match?(tick) ? tick : cron.next_time(tick)
    due_times = []
    while time && time < window_end
      due_times << time
      time = cron.next_time(time)
    end
    due_times
  rescue ArgumentError
    []
  end

  def enqueue_backup(backup, tick, due_time)
    at = due_time > tick ? due_time : nil
    GoodJob::CurrentThread.within do |current_thread|
      current_thread.cron_key = nil
      current_thread.cron_at = nil
      backup.perform_job(nil, at: at)
    end
  end
end
