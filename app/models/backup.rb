# frozen_string_literal: true

require 'pathname'

class Backup < ApplicationRecord
  include BackupFile

  scope :enabled_jobs, -> { where(enabled: true) }

  validates :key, uniqueness: true, on: :create
  validates :key, :schedule, presence: true
  validate :correct_schedule

  before_save :strip_enabled_apps

  before_destroy :remove_storage

  def apps
    App.where(id: enabled_apps)
  end

  def perform_job(user_id, at: nil)
    job = BackupJob
    job = job.set(wait_until: at) unless at.nil?
    job.perform_later(id, user_id)
  end

  def find_file(filename)
    file = Dir.glob(File.join(backup_path, filename)).first
    return unless file

    Pathname.new(file)
  end

  def backup_files
    Dir.glob(File.join(backup_path, '*.tar')).each_with_object([]) do |file, obj|
      backup_file = BackupFile.new(file)
      next unless backup_file.completed?

      obj << backup_file
    end.sort_by(&:ctime).reverse!
  end

  def performing_jobs
    GoodJob::Job.unfinished
      .labeled("zealot_backup:#{id}")
      .order(created_at: :desc)
      .map { |good_job| performing_job(good_job) }
  end

  # Returns PerformingJob instance
  def performing_job(provider_job_id)
    # job is GoodJob::Job or provider_job_id is GoodJob::Job id from active job
    good_job = provider_job_id.is_a?(GoodJob::Job) ? provider_job_id : GoodJob::Job.find(provider_job_id)
    activejob_status = ActiveJob::Status.get(good_job.id)
    PerformingJob.new(good_job, activejob_status)
  end

  def destroy_directory(name)
    Dir.glob(File.join(backup_path, "#{name}*")).each do |file|
      FileUtils.rm_rf(file)
    end
  end

  def remove_background_jobs(job_id = nil)
    status = ActiveJob::Status.get(job_id)
    job = GoodJob::Job.find_by(id: job_id)
    unfinished = job.present? && job.finished_at.blank?
    running = unfinished && job.performed_at.present?

    if status.present?
      destroy_directory(status[:file]) if unfinished && status[:file].present?
      status.delete unless running
    end
    return unless job

    if unfinished
      discard_background_job(job, running: running)
    else
      job.destroy
    end
  end

  def backup_path
    @backup_path ||= Rails.root.join(Setting.backup[:path], key)
  end

  private

  def discard_background_job(job, running:)
    if running
      job.force_discard_job('Cancelled by admin')
    else
      job.discard_job('Cancelled by admin')
    end
  rescue StandardError
    begin
      job.force_discard_job('Cancelled by admin')
    rescue StandardError
      nil
    end
  end

  def correct_schedule
    parser = Fugit.do_parse(self.schedule)
    klass = parser.class

    raise ArgumentError, "Not match cron expression: #{klass}" unless klass == Fugit::Cron
  rescue ArgumentError => e
    errors.add(:schedule, :invalid)
  end

  def strip_enabled_apps
    enabled_apps.compact!
  end

  def remove_storage
    FileUtils.rm_rf(backup_path)
  end
end
