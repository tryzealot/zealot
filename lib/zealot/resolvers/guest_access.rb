# frozen_string_literal: true

module Zealot
  module Resolvers
    # Single source of truth for public guest access in an organization.
    #
    # `Setting.guest_mode` is the global switch, but a licensed Pro
    # multi-organization install keeps guest access confined to the default
    # organization. Policies, controllers, and helpers must ask this resolver
    # instead of spelling that rule out themselves.
    class GuestAccess
      class << self
        def active?(organization: nil)
          return false unless !!Setting.guest_mode
          return false if RoleResolver.multi_org_enabled? && !RoleResolver.default_org?(organization)

          true
        end
      end
    end
  end
end
