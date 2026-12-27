# frozen_string_literal: true

class ChannelPolicy < ApplicationPolicy
  def index?
    app_user?
  end

  def show?
    app_user?
  end

  def new?
    record_in_org? && api_token_allows_record_app? && manage?
  end

  def create?
    record_in_org? && api_token_allows_record_app? && manage?
  end

  def edit?
    record_in_org? && api_token_allows_record_app? && manage?
  end

  def update?
    record_in_org? && api_token_allows_record_app? && manage?
  end

  def destroy?
    record_in_org? && api_token_allows_record_app? && manage?
  end

  def destroy_releases?
    record_in_org? && api_token_allows_record_app? && manage?
  end

  def versions?
    app_user?
  end

  def branches?
    app_user?
  end

  def release_types?
    app_user?
  end

  class Scope < Scope
    def resolve
      scope.all
    end
  end

  private

  def app_user?
    return false unless record_in_org? && api_token_allows_record_app?
    return true if guest_mode? || admin? || manage?
    return true if app_collaborator?
    return true if organization_role_present?

    false
  end
end
