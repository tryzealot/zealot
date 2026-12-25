# frozen_string_literal: true

require 'uri'

module Zealot
  # Builds the temporary redirect target when a request addressed a slug-aliased
  # record through one of its former slugs or subdomains. The target points at
  # the record's current address and preserves the remaining path and query.
  module SlugAliasRedirect
    module_function

    def location_for(request:, record:, path_parameter: :org_slug)
      return nil unless request && record
      return nil unless record.respond_to?(:slug_aliases)
      return nil if record.respond_to?(:persisted?) && !record.persisted?
      return nil unless record.respond_to?(:slug)

      current_slug = record.slug.to_s
      return nil if current_slug.empty?

      current_subdomain = current_subdomain_for(record, current_slug)
      requested_subdomain = Zealot::HostRouting.tenant_subdomain_for(request)
      requested_path_slug = path_slug_for(request, path_parameter)

      old_path_slug = requested_path_slug if former_slug?(record, requested_path_slug)
      old_subdomain = requested_subdomain if former_slug?(record, requested_subdomain)
      return nil unless old_path_slug || old_subdomain

      new_path = if old_path_slug
        replace_leading_segment(request.path, old_path_slug, current_slug)
      else
        request.path
      end

      location = if old_subdomain
        subdomain_location(request, new_path, current_subdomain)
      else
        new_path
      end

      append_query(location, request.query_string)
    end

    def path_slug_for(request, path_parameter)
      return nil unless request.respond_to?(:path_parameters)
      parameters = request.path_parameters
      return nil unless parameters.respond_to?(:[])

      (parameters[path_parameter] || parameters[path_parameter.to_s]).presence
    end

    def current_subdomain_for(record, current_slug)
      return current_slug unless record.respond_to?(:subdomain)

      record.subdomain.presence || current_slug
    end

    # Alias detection goes through the same resolution seam as tenant routing:
    # a current slug/subdomain is never an alias, and only an alias owned by
    # this record can trigger a redirect.
    def former_slug?(record, requested)
      return false if requested.blank?
      return false unless record.respond_to?(:id) && record.id.present?

      resolution = SlugAlias.resolve(requested, scope: record.class)
      resolution.aliased? && resolution.record.id.to_s == record.id.to_s
    end

    def replace_leading_segment(path, old_slug, new_slug)
      path.to_s.sub(%r{\A/#{Regexp.escape(old_slug.to_s)}(?=/|\z)}, "/#{new_slug}")
    end

    def subdomain_location(request, path, new_subdomain)
      base = Zealot::HostRouting.configured_site_domain
      return path if base.nil? || base.empty?

      uri = URI.parse(request.base_url)
      uri.host = "#{new_subdomain}.#{base}"
      "#{uri}#{path}"
    end

    def append_query(location, query_string)
      return location if query_string.blank?

      separator = location.include?('?') ? '&' : '?'
      "#{location}#{separator}#{query_string}"
    end
  end
end
