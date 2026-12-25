# frozen_string_literal: true

module UserRoles
  extend ActiveSupport::Concern

  included do
    scope :admins, -> { where(role: :admin) }
    scope :developers, -> { where(role: :developer) }
    scope :members, -> { where(role: :member) }
  end

  def guest?
    false
  end

  def signed_in?
    true
  end

  def grant_admin!
    update!(role: :admin)
  end

  def revoke_admin!
    update!(role: :member)
  end

  def role_name
    key = normalized_role == 'admin' ? :admin : :member

    Setting.builtin_roles[key]
  end
end
