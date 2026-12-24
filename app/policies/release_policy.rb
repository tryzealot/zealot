# frozen_string_literal: true

class ReleasePolicy < ApplicationPolicy

  def show?
    true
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
    true
  end

  class Scope < Scope
    def resolve
      scope.all
    end
  end

  private

  # A release has no organization_id of its own; ownership comes from the app
  # through channel and scheme. Keep the same tenant boundary as AppPolicy.
  def record_in_org?
    return true unless org&.respond_to?(:persisted?) && org.persisted?
    return false unless record.respond_to?(:app)

    app = record.app
    return false unless app
    return true unless app.respond_to?(:organization_id)

    app.organization_id == org.id
  end

  def enabled_auth?
    record.channel.password.present?
  end
end
