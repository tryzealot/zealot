# frozen_string_literal: true

# Disable error report to set ZEALOT_SENTRY_DISABLE=true, enabled by default.
if !ActiveModel::Type::Boolean.new.cast(ENV['ZEALOT_SENTRY_DISABLE'] || false)
  Sentry.init do |config|
    config.dsn = ENV['ZEALOT_SENTRY_DSN'] || 'https://820949936e0ae8d07ed7143b2723f989@o333914.ingest.us.sentry.io/1878137'

    config.release = Zealot::Application::VERSION
    config.sdk_logger = Rails.logger
    config.debug = Rails.env.development?
    config.environment = Rails.env
    config.enabled_environments = %w[production development]
    config.spotlight = Rails.env.development?

    config.rails.report_rescued_exceptions = false
    config.rails.register_error_subscriber = true
    config.rails.structured_logging.enabled = true
    config.breadcrumbs_logger = %i[active_support_logger sentry_logger http_logger]
    config.enabled_patches << :faraday << :graphql << :good_job_cron

    config.data_collection.stack_frame_variables = true
    config.data_collection.user_info = true
    config.data_collection.cookies = true
    config.data_collection.http_headers.request = true

    config.excluded_exceptions += [
      'ActionController::MissingFile',
      'ActiveRecord::RecordInvalid',
      'ActiveRecord::NoDatabaseError',
      'ActiveRecord::PendingMigrationError',
      'TinyAppstoreConnect::ConnectAPIError',
      'PG::ConnectionBad',
      'AppInfo::Error',
      'AppInfo::UnknownFormatError',
      'AppInfo::NotFoundError',
      'AppInfo::ParseError',
      'Pundit::NotAuthorizedError',
      'CarrierWave::InvalidParameter',
      'Zealot::Error::RecordNotFound',
      'Zealot::Error::AppArchivedDeny',
      'Interrupt',
      'SystemExit',
      'Errno::ENOSPC',
    ]

    bot_user_agent_regex = /bot|spider|crawl|scanner/i
    default_trace_rate = ENV.fetch('ZEALOT_SENTRY_TRACES_SAMPLE_RATE', '0.02').to_f
    config.traces_sampler = lambda do |sampling_context|
      env = sampling_context[:env] || {}
      user_agent = env['HTTP_USER_AGENT'].to_s
      return 0.0 if user_agent.match?(bot_user_agent_regex)

      transaction_context = sampling_context[:transaction_context]
      name = transaction_context[:name] || ''

      return 0.0 if name.match?(/HealthCheck|up|health|ping/i)

      default_trace_rate
    end
    config.profiles_sample_rate = nil

    config.before_send = lambda do |event, _hint|
      headers = event.request&.headers || {}
      user_agent = headers['User-Agent'] || headers['HTTP_USER_AGENT'] || ''
      return nil if user_agent.match?(bot_user_agent_regex)

      event
    end

    config.before_send_transaction = lambda do |event, _hint|
      return nil if event.transaction.to_s.end_with?('#raise_not_found')

      event
    end
  end

  Sentry.set_tags(
    docker_tag: ENV['DOCKER_TAG'].presence || 'development',
    vcs_ref: (ENV['ZEALOT_VCS_REF'] || ENV['HEROKU_SLUG_COMMIT']).presence,
    locale: I18n.default_locale
  )
end
