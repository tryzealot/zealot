# frozen_string_literal: true

module SettingHelper
  extend ActiveSupport::Concern

  REPO_URL = 'https://github.com/tryzealot/zealot'

  class_methods do
    def builtin_schemes
      [
        I18n.t('settings.preset_schemes.beta', default: 'Beta'),
        I18n.t('settings.preset_schemes.adhoc', default: 'AdHoc'),
        I18n.t('settings.preset_schemes.production', default: 'Production')
      ]
    end

    def builtin_roles
      {
        member: I18n.t('settings.preset_role.member', default: 'Member'),
        developer: I18n.t('settings.preset_role.developer', default: 'Developer'),
        admin: I18n.t('settings.preset_role.admin', default: 'Admin')
      }
    end

    def builtin_appearances
      {
        light: I18n.t('settings.site_appearance.light', default: 'light'),
        dark: I18n.t('settings.site_appearance.dark', default: 'dark'),
        auto: I18n.t('settings.site_appearance.auto', default: 'auto')
      }
    end

    def builtin_light_themes
      %w[
        light
        cupcake
        bumblebee
        emerald
        corporate
        retro
        cyberpunk
        valentine
        garden
        lofi
        pastel
        fantasy
        wireframe
        cmyk
        autumn
        acid
        lemonade
        winter
        nord
        caramellatte
        silk
      ]
    end

    def builtin_dark_themes
     %w[
        dark
        synthwave
        halloween
        forest
        aqua
        black
        luxury
        dracula
        business
        night
        coffee
        dim
        sunset
        abyss
      ]
    end

    def builtin_install_limited
      [ 'MicroMessenger', 'DingTalk' ]
    end

    def site_https
      Rails.env.production? || ENV['ZEALOT_USE_HTTPS'].present?
    end

    def site_configs
      group_configs.each_with_object({}) do |(scope, items), obj|
        obj[scope] = items.each_with_object({}) do |item, inner|
          key = item[:key]
          value = send(key.to_sym)
          restart_required = item[:options][:restart_required] || false
          inner[key] = {
            value: value,
            readonly: item[:readonly],
            restart_required: restart_required
          }
        end
      end
    end

    def site_timezone
      ENV['TIME_ZONE'] || Rails.configuration.time_zone
    end

    def need_restart?
      Rails.configuration.x.restart_required == true
    end

    def restart_required!
      Rails.configuration.x.restart_required = true
    end

    def clear_restart_flag!
      Rails.configuration.x.restart_required = false
    end

    def find_or_default(var:)
      find_by(var: var) || new(var: var)
    end

    def group_configs
      defined_fields.select { |v| v[:options][:display] == true }.group_by { |v| v[:scope] || :misc }
    end

    def host
      "#{protocol}#{site_domain}"
    end

    def protocol
      site_https ? 'https://' : 'http://'
    end

    def url_options
      {
        host: site_domain,
        protocol: protocol,
        trailing_slash: false
      }
    end

    def repo_url
      REPO_URL
    end

    def sensitive_key?(key)
      return false if key.blank? || key.to_s == 'token_expiry_in_minutes'

      name = key.to_s
      probe = 'setting-sensitive-probe'
      filter = ActiveSupport::ParameterFilter.new(Rails.application.config.filter_parameters)
      filter.filter(name => probe)[name] != probe
    end

    def sensitive_hash?(data)
      return false unless data.is_a?(Hash)

      data.keys.any? { |key| sensitive_key?(key) }
    end

    def default_domain
      site_https ? 'localhost' : "localhost:#{ENV['ZEALOT_PORT'] || 3000}"
    end

    def version_info(suffix: false)
      version = Setting.version
      docker_tag = ENV['DOCKER_TAG']
      return "#{version}-dev" if Rails.env.development?
      return version if !docker_tag.present? || !suffix

      "#{version}-#{docker_tag}"
    end

    protected

    # Helper method for casting string to boolean using ActiveModel::Type::Boolean
    def to_bool(value)
      ActiveModel::Type::Boolean.new.cast(value)
    end

  end
end
