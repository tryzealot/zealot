# frozen_string_literal: true

class MetadatumPolicy < ApplicationPolicy

  def show?
    return false unless record_in_org?
    return true if user_signed_in?
    return true if guest? && guest_mode?

    false
  end

  def new?
    user_signed_in?
  end

  # Workspace-wide teardown management. The teardown list and the dashboard
  # count call this with the Metadatum class, not a row, so it answers only
  # "may this visitor see every teardown?". Per-row ownership and app grants
  # stay in show?/destroy?.
  def update?
    user_signed_in? && admin?
  end

  def destroy?
    record_in_org? && user_signed_in? && (owner? || manage?)
  end

  class Scope < Scope
    def resolve
      org_scope
    end
  end

  private

  def record_in_org?
    return true unless org&.respond_to?(:persisted?) && org.persisted? && record.respond_to?(:organization_id)

    record.organization_id.nil? || record.organization_id == org.id
  end

  def owner?
    record.user == user
  end
end
