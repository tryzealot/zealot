# frozen_string_literal: true

class DevicePolicy < ApplicationPolicy
  def index?
    !api_token_app_scoped? && super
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

  private

  def unscoped_system_admin?
    !api_token_app_scoped? && system_admin?
  end
end
