# frozen_string_literal: true

class WebHookPolicy < ApplicationPolicy
  def show?
    system_admin?
  end

  def test?
    system_admin?
  end

  def console?
    system_admin?
  end

  def enable?
    system_admin?
  end

  def disable?
    system_admin?
  end

  class Scope < Scope
    def resolve
      scope.all
    end
  end
end
