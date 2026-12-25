# frozen_string_literal: true

class SettingPolicy < ApplicationPolicy
  def show?
    system_admin?
  end

  def create?
    system_admin?
  end

  def new?
    system_admin?
  end

  def update?
    system_admin? && editable_record?
  end

  def edit?
    system_admin? && editable_record?
  end

  def destroy?
    system_admin? && editable_record?
  end

  private

  def editable_record?
    !record.respond_to?(:editable?) || record.editable?
  end


  class Scope < Scope
    def resolve
      scope.all
    end
  end
end
