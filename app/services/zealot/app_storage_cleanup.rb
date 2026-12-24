# frozen_string_literal: true

require 'fileutils'

module Zealot
  # Removes the upload directories owned by host Apps.
  #
  # Callers that hard-delete apps or records owning apps can use this seam
  # instead of recreating upload paths. Paths are derived from the host
  # uploaders' `store_dir` definitions, and empty parent directories are pruned
  # up to the shared uploads root so no orphaned app trees remain.
  class AppStorageCleanup
    def self.call(apps)
      new(apps).call
    end

    def initialize(apps)
      @apps = Array(apps).compact
    end

    def call
      apps.each { |app| cleanup_app(app) }
    end

    private

    attr_reader :apps

    def cleanup_app(app)
      uploaders_for(app).each do |uploader|
        path = store_path(uploader)
        FileUtils.rm_rf(path)
        prune_empty_parents(File.dirname(path), uploader.root)
      end
    end

    def uploaders_for(app)
      release_uploaders = app.schemes.includes(channels: :releases).flat_map do |scheme|
        scheme.channels.flat_map do |channel|
          channel.releases.flat_map { |release| [release.file, release.icon] }
        end
      end

      debug_uploaders = app.debug_files.map(&:file)
      release_uploaders + debug_uploaders
    end

    def store_path(uploader)
      File.expand_path(uploader.store_dir, uploader.root.to_s)
    end

    def prune_empty_parents(path, root)
      uploads_root = File.expand_path(ApplicationUploader.new.base_store_dir, root.to_s)
      while path.start_with?("#{uploads_root}#{File::SEPARATOR}") && path != uploads_root
        Dir.rmdir(path)
        path = File.dirname(path)
      end
    rescue SystemCallError
      nil
    end
  end
end
