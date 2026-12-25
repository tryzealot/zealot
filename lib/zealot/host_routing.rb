# frozen_string_literal: true

module Zealot
  # Resolves a tenant label from the request host relative to the deployment's
  # configured site domain. The base host and `www` are not tenant labels.
  module HostRouting
    WWW_SUBDOMAIN = 'www'

    module_function

    def configured_site_domain
      return nil unless defined?(::Setting) && ::Setting.respond_to?(:site_domain)

      normalize_host_domain(::Setting.site_domain)
    end

    def normalize_host_domain(value)
      value.to_s.strip.downcase
           .sub(%r{\Ahttps?://}, '')
           .split('/').first.to_s
           .sub(/:\d+\z/, '')
           .sub(/\.\z/, '')
    end

    def tenant_subdomain_for(request)
      host = normalize_host_domain(request&.host)
      base = configured_site_domain
      return nil if host.empty? || base.nil? || base.empty?
      return nil if host == base

      suffix = ".#{base}"
      return nil unless host.end_with?(suffix)

      label = host.delete_suffix(suffix)
      return nil if label.empty? || label.include?('.')
      return nil if label == WWW_SUBDOMAIN

      label
    end
  end
end
