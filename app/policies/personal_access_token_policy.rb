# frozen_string_literal: true

class PersonalAccessTokenPolicy < ApplicationPolicy
  def index?
    unscoped_owner_or_class?
  end

  def show?
    unscoped_owner_or_class?
  end

  def create?
    unscoped_owner_or_class?
  end

  def update?
    unscoped_owner_or_class?
  end

  def regenerate?
    unscoped_owner_or_class?
  end

  def revoke?
    unscoped_owner_or_class?
  end

  def destroy?
    unscoped_owner_or_class?
  end

  private

  def unscoped_owner_or_class?
    return false if api_token_app_scoped?
    return false unless user_signed_in?
    return true if record.is_a?(Class)

    record.user_id == user.id
  end
end
