# frozen_string_literal: true

class UserPolicy < ApplicationPolicy

  def index?
    system_admin?
  end

  def show?
    system_admin?
  end

  def create?
    system_admin?
  end

  def update?
    system_admin?
  end

  def destroy?
    system_admin?
  end

  def me?
    user_signed_in?
  end

  def search?
    system_admin?
  end

  def lock?
    system_admin?
  end

  def unlock?
    system_admin?
  end

  def resend_confirmation?
    system_admin?
  end
  class Scope < Scope
    def resolve
      scope.all
    end
  end
end
