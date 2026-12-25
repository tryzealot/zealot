# frozen_string_literal: true

module Zealot
  # Thin host-side seam for tenant scoping.
  #
  # Community Edition owns no organization tables or `organization_id` columns,
  # so its default scoper is a no-op. Pro registers a concrete scoper at engine
  # boot to enforce tenant boundaries across `App`, `Metadatum`, and app-owned
  # child models (`Scheme`, `Channel`, `Release`, `DebugFile`).
  module TenantScope
    DEFAULT_SCOPER = Object.new.tap do |scoper|
      def scoper.relation(scope, organization:)
        scope
      end

      def scoper.belongs_to?(_record, organization:)
        true
      end
    end.freeze

    class << self
      def scoper
        @scoper || DEFAULT_SCOPER
      end

      def scoper=(callable)
        @scoper = callable
      end

      def reset!
        @scoper = nil
      end

      def relation(scope, organization:)
        scoper.relation(scope, organization: organization)
      end

      def belongs_to?(record, organization:)
        scoper.belongs_to?(record, organization: organization)
      end
    end
  end
end
