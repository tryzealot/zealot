# frozen_string_literal: true

class AppPolicy < ApplicationPolicy
  def index?
    user_signed_in_or_guest_mode?
  end

  def show?
    record_in_org? && api_token_allows_record_app? && app_user?
  end

  def create?
    return false if api_token_app_scoped?

    manage? || member_can_create_apps?
  end

  # `AppsController#new` authorizes with Pundit's `new?`, so it shares the
  # create rule instead of falling back to `manage?`.
  def new?
    create?
  end

  def edit?
    record_in_org? && api_token_allows_record_app? && manage?
  end

  def update?
    record_in_org? && api_token_allows_record_app? && manage?
  end

  def destroy?
    record_in_org? && api_token_allows_record_app? && admin?
  end

  def new_owner?
    record_in_org? && api_token_allows_record_app? && admin?
  end

  def update_owner?
    record_in_org? && api_token_allows_record_app? && admin?
  end

  def archive?
    record_in_org? && api_token_allows_record_app? && admin?
  end

  def archived?
    record_in_org? && api_token_allows_record_app? && admin?
  end

  def unarchive?
    record_in_org? && api_token_allows_record_app? && admin?
  end

  class Scope < Scope
    def resolve
      relation = org_scope
      return relation unless Current.api_token&.app_scoped?

      relation.where(id: Array(Current.api_token.permitted_app_ids))
    end
  end

  private

  def app_user?
    return true if guest_mode?
    return true if admin?
    return true if manage?
    return true if app_collaborator?
    return true if organization_role_present?

    false
  end

  def member_can_create_apps?
    return false unless member?
    # Pro's matrix keeps an organization `member` read-only. Detect the
    # organization-derived role rather than only `Current.role`, because the
    # API leaves `Current.role` unset and falls back to the membership row.
    return false if Zealot::Resolvers::RoleResolver.organization_role(user: user, organization: org).present?

    Setting.members_can_create_apps
  end
end
