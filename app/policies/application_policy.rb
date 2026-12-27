# frozen_string_literal: true

class ApplicationPolicy
  attr_reader :user, :org, :record

  def initialize(user, record)
    # user may be a context (Struct with :user, :org) from pundit_user or a raw user
    @user = user.respond_to?(:user) ? user.user : user
    @org  = (user.respond_to?(:org) && user.org) || Current.organization
    @record = record
  end

  def index?
    user_signed_in_or_guest_mode?
  end

  def show?
    false
  end

  def create?
    manage?
  end

  def new?
    manage?
  end

  def update?
    manage?
  end

  def edit?
    manage?
  end

  def destroy?
    manage?
  end

  def scope
    Pundit.policy_scope!(user, record.class)
  end

  def admin?
    effective_role == 'admin' || effective_role == 'owner'
  end

  # Global account and installation administration belongs to the System
  # Admin only; an organization or app role must never elevate a caller here.
  def system_admin?
    user.respond_to?(:admin?) && user.admin?
  end

  def developer?
    effective_role == 'developer'
  end

  def member?
    effective_role == 'member'
  end

  # Policy-level write predicate built from the effective role. This is
  # deliberately not a User predicate: there is no global `User#manage?`
  # shortcut, so a legacy global developer writes only through an app grant.
  def manage?
    admin? || developer?
  end

  delegate :guest?, to: :user, allow_nil: true

  class Scope
    attr_reader :user, :org, :scope

    def initialize(user, scope)
      @user = user.respond_to?(:user) ? user.user : user
      @org  = (user.respond_to?(:org) && user.org) || Current.organization
      @scope = scope
    end

    def resolve
      org_scope
    end

    protected

    def org_scope
      Zealot::TenantScope.relation(scope, organization: org)
    end
  end

  protected

  # The role in effect for this request. Delegates to the deep RoleResolver
  # to synthesize System Admin, Organization Role, and App Collaborator.
  def effective_role
    Zealot::Resolvers::RoleResolver.resolve(
      user: user,
      record: record,
      organization: org
    )
  end

  def user_signed_in_or_guest_mode?
    return true if user_signed_in?
    return true if guest? && guest_mode?

    false
  end

  def guest_mode?
    Zealot::Resolvers::GuestAccess.active?(organization: org)
  end

  def user_signed_in?
    user.present? && !user.try(:guest?)
  end

  # In CE (or a downgraded Pro install) app-owned resources are visible only to
  # collaborators. Licensed multi-org grants default-org members read access,
  # so that case is handled by the policy that opts into it.
  def app_collaborator?
    app = record.is_a?(App) ? record : (record.respond_to?(:app) ? record.app : nil)
    return false unless app && user.respond_to?(:id) && user.id

    app.collaborators.exists?(user_id: user.id)
  end

  def organization_role_present?
    Zealot::Resolvers::RoleResolver.organization_role(user: user, organization: org).present?
  end

  # App-owned records must belong to the resolved persisted organization when
  # the tenant is database-backed; CE's singleton organization is not persisted
  # and therefore does not filter records.
  def record_in_org?
    return true if record.is_a?(Class)

    Zealot::TenantScope.belongs_to?(record, organization: org)
  end

  def api_token_app_scoped?
    Current.api_token&.app_scoped? == true
  end

  def api_token_allows_record_app?
    token = Current.api_token
    return true unless token&.app_scoped?
    return true if record.is_a?(Class)

    app = resolve_record_app
    return false if app.nil?

    token.allows_app?(app)
  end

  def resolve_record_app
    return nil if record.is_a?(Class)
    return record if record.is_a?(App)
    return record.app if record.respond_to?(:app) && record.app.present?
    return record.channel.app if record.respond_to?(:channel) && record.channel&.app.present?

    nil
  end
end
