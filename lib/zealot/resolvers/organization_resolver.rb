# frozen_string_literal: true

module Zealot
  module Resolvers
    class OrganizationResolver
      class << self
        def resolve(request: nil, user: nil)
          record = resolver.call(request: request, user: user)
          resolve_alias(request, record) || record
        end
        alias_method :current, :resolve

        def resolver
          @resolver ||= default_resolver
        end

        def resolver=(callable)
          @resolver = callable
        end

        def reset!
          @resolver = nil
        end

        private

        # Host-owned alias fallback. The resolver may be replaced by an engine,
        # but alias resolution still goes through the shared SlugAlias seam so
        # an old path slug or subdomain reaches the record that now owns it.
        # CE records do not opt into aliases, so this is a no-op there.
        def resolve_alias(request, record)
          return nil unless request && record
          return nil unless defined?(::SlugAlias)
          return nil unless record.respond_to?(:slug_aliases)

          [tenant_label(request), path_label(request)].compact.each do |label|
            resolution = ::SlugAlias.resolve(label, scope: record.class)
            return resolution.record if resolution.aliased?
          end
          nil
        rescue StandardError
          nil
        end

        def tenant_label(request)
          return nil unless defined?(::Zealot::HostRouting)

          ::Zealot::HostRouting.tenant_subdomain_for(request)
        end

        def path_label(request)
          parameters = request.respond_to?(:path_parameters) ? request.path_parameters : nil
          return nil unless parameters.respond_to?(:[])

          (parameters[:org_slug] || parameters['org_slug']).presence
        end

        def default_resolver
          ->(request: nil, user: nil) { ::Organization.new }
        end
      end
    end
  end
end
