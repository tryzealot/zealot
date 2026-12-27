# frozen_string_literal: true

class UserPolicy < ApplicationPolicy
  def index?
    unscoped_system_admin?
  end

  def show?
    unscoped_system_admin?
  end

  def new?
    unscoped_system_admin?
  end

  def create?
    unscoped_system_admin?
  end

  def edit?
    unscoped_system_admin?
  end

  def update?
    unscoped_system_admin?
  end

  def destroy?
    unscoped_system_admin?
  end

  def me?
    user_signed_in?
  end

  def search?
    unscoped_system_admin?
  end

  def lock?
    unscoped_system_admin?
  end

  def unlock?
    unscoped_system_admin?
  end

  def resend_confirmation?
    unscoped_system_admin?
  end

  class Scope < Scope
    def resolve
      return scope.none if Current.api_token&.app_scoped?

      scope.all
    end
  end

  private

  def unscoped_system_admin?
    !api_token_app_scoped? && system_admin?
  end
end
