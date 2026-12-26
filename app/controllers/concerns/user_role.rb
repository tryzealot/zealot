# frozen_string_literal: true

module UserRole
  extend ActiveSupport::Concern

  # Controller-side counterpart of ApplicationPolicy#user_signed_in_or_guest_mode?.
  # Signed-in accounts always pass; a GuestUser passes only when guest access
  # is active for the resolved organization.
  def user_signed_in_or_guest_mode?
    return true if user_signed_in?

    current_user.present? && current_user.respond_to?(:guest?) && current_user.guest? && guest_access_active?
  end
end
