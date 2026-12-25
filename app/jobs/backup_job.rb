# frozen_string_literal: true

require 'fileutils'
require_relative '../../lib/zealot/backup/manager'

class BackupJob < ApplicationJob
  include GoodJob::ActiveJobExtensions::InterruptErrors
  include ActiveJob::Status

  class Error < StandardError; end
  class MaxKeepsLimitedError < Error; end

  # Declared before the concurrency extension so its retry_on handler for
  # ConcurrencyExceededError takes precedence over this catch-all handler.
  rescue_from(StandardError) do |e|
    handle_failure(e, t('active_job.backup.failures.unknown', message: e.message))
  end

  include GoodJob::ActiveJobExtensions::Concurrency

  queue_as :schedule

  self.good_job_labels = [-> { "zealot_backup:#{arguments.first}" }]

  good_job_concurrency_rule(label: 'zealot_backup', apply_label: true, perform_limit: 1)

  rescue_from(BackupJob::MaxKeepsLimitedError) do |e|
    handle_failure(e, t('active_job.backup.failures.max_keeps_limited', key: @backup.key))
  end

  rescue_from(Zealot::Backup::DatabaseError) do |e|
    key = e.is_a?(Zealot::Backup::DumpDatabaseError) ?
      'active_job.backup.failures.dump_command' : 'active_job.backup.failures.restore_command'
    handle_failure(e, t(key, message: e.message))
  end

  rescue_from(Errno::ENOSPC) do |e|
    handle_failure(e, t('active_job.backup.failures.storage_full', key: @backup.key))
  end

  discard_on GoodJob::InterruptError do |job, error|
    job.send(:handle_interrupted, error)
  end

  def perform(backup_id, user_id = nil)
    @archive_complete = false
    @user_id = user_id
    @backup = Backup.find(backup_id)
    @manager = Zealot::Backup::Manager.new(backup_path, logger)

    @job = @backup.performing_job(provider_job_id)
    @target = ActionView::RecordIdentifier.dom_id(@job.job, :backup)

    update_status('start')

    catch(:cancelled) do
      check_cancelled!
      prepare
      check_cancelled!
      dump_database
      check_cancelled!
      dump_apps
      check_cancelled!
      pack
      check_cancelled!
      checksum
      check_cancelled!
      remove_old
      check_cancelled!
      cleanup
      check_cancelled!
      notify_completed
      notification
    end
  ensure
    @manager&.cleanup
  end

  private

  def prepare
    update_status(__method__, progress: 10)
    backup_max_keeps_check

    @manager.precheck(false)
    FileUtils.mkdir_p(backup_path)
  end

  def dump_database
    update_status(__method__, progress: 20)
    return unless @backup.enabled_database

    @manager.dump_database
  end

  def dump_apps
    update_status(__method__, progress: 50)
    return if @backup.enabled_apps.empty?

    @manager.dump_uploads(app_ids: @backup.enabled_apps)
  end

  def pack
    update_status(__method__, progress: 80)

    @manager.write_info
    @manager.pack
  end

  def checksum
    update_status(__method__, progress: 90)
    @manager.checksum
    @archive_complete = true
  end

  def remove_old
    update_status(__method__, progress: 95)

    @manager.remove_old(@backup.max_keeps)
  end

  def cleanup
    update_status(__method__, progress: 99)
  end

  def notify_completed
    broadcast_job_removed

    broadcast_safely do
      Turbo::StreamsChannel.broadcast_replace_to(
        [@backup, :completed_jobs],
        target: 'completed_jobs',
        partial: 'admin/backups/job_completed',
        locals: { backup: @backup, backup_files: @backup.backup_files }
      )
    end
  end

  def notification
    notificate_success(
      user_id: @user_id,
      type: 'backup',
      message: t('active_job.backup.success', key: @backup.key)
    )
  rescue StandardError => e
    logger.warn("Backup notification failed: #{e.class}: #{e.message}")
  end

  def backup_max_keeps_check
    return if @backup.max_keeps < 0
    raise MaxKeepsLimitedError, 'Max keeps is zero, can not backup' if @backup.max_keeps.zero?
  end

  def cancelled?
    return false unless @job

    GoodJob::Job.where(id: @job.job.id).where.not(finished_at: nil).exists?
  end

  def check_cancelled!
    return unless cancelled?

    cleanup_partial_output
    status.delete
    broadcast_job_removed
    throw :cancelled
  end

  def handle_failure(error, message)
    logger.error("#{error.class}: #{error.message}")
    status.catch_exception(error)
    cleanup_partial_output
    notificate_failure(user_id: @user_id, type: 'backup', message: message)
    broadcast_job_removed
    raise error
  end

  def handle_interrupted(error)
    @backup = Backup.find_by(id: arguments.first)
    @user_id = arguments.second
    logger.error("#{error.class}: #{error.message}")
    return unless @backup

    status.catch_exception(error)
    cleanup_partial_output
    notificate_failure(
      user_id: @user_id,
      type: 'backup',
      message: t('active_job.backup.failures.interrupted', key: @backup.key)
    )

    @job = @backup.performing_job(provider_job_id) if provider_job_id.present?
    @target = ActionView::RecordIdentifier.dom_id(@job.job, :backup) if @job
    broadcast_job_removed
  end

  def cleanup_partial_output
    return if @archive_complete
    return unless @backup

    filename = status[:file] || @manager&.tar_filename
    @backup.destroy_directory(filename) if filename.present?
  rescue StandardError => e
    logger.warn("Failed to clean up backup files: #{e.message}")
  end

  def broadcast_job_removed
    return unless @backup && @target

    broadcast_safely do
      Turbo::StreamsChannel.broadcast_remove_to(
        [@backup, :inprocessing_jobs],
        target: @target
      )
      unless other_performing_job?
        Turbo::StreamsChannel.broadcast_remove_to(
          [@backup, :inprocessing_jobs],
          target: 'inprogress_jobs'
        )
      end
    end
  end

  def other_performing_job?
    @backup.performing_jobs.any? { |performing| performing.job.id != @job.job.id }
  end

  def update_status(value, **params)
    status.update(status_attributes(value, **params), force: true)

    broadcast_status(value) if @job
  end

  def status_attributes(value, **params)
    {
      stage: value.to_s,
      total: 100,
      backup_key: @backup&.key,
      file: @manager&.tar_filename
    }.merge(params)
  end

  def broadcast_status(value)
    broadcast_safely do
      if value.to_s == 'start'
        Turbo::StreamsChannel.broadcast_replace_to(
          [@backup, :inprocessing_jobs],
          target: 'inprocessing_jobs',
          partial: 'admin/backups/job_inprocess',
          locals: { backup: @backup, performing_jobs: @backup.performing_jobs }
        )
      else
        Turbo::StreamsChannel.broadcast_replace_to(
          [@backup, :inprocessing_jobs],
          target: @target,
          partial: 'admin/backups/job',
          locals: { job: @job, backup: @backup }
        )
      end
    end
  end

  def broadcast_safely
    yield
  rescue StandardError => e
    logger.warn("Backup broadcast failed: #{e.class}: #{e.message}")
  end

  def backup_path
    @backup_path ||= @backup.backup_path
  end
end
