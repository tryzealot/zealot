# frozen_string_literal: true

class ReleasePolicy < ApplicationPolicy

  def show?
    record_in_org?
  end

  def new?
    record_in_org? && manage?
  end

  def create?
    record_in_org? && manage?
  end

  def edit?
    record_in_org? && manage?
  end

  def update?
    record_in_org? && manage?
  end

  def destroy?
    record_in_org? && manage?
  end

  def auth?
    record_in_org?
  end

  class Scope < Scope
    def resolve
      scope.all
    end
  end

  private

  def enabled_auth?
    record.channel.password.present?
  end
end
