# frozen_string_literal: true

module GraphqlAuthorization
  extend ActiveSupport::Concern

  PunditActor = Struct.new(:user, :org)

  included do
    include Pundit::Authorization
  end

  def authorize!(action, record)
    actor = PunditActor.new(current_user, current_org)
    policy = Pundit.policy!(actor, record)

    unless policy.public_send(:"#{action}?")
      raise GraphQL::ExecutionError, "Not authorized to #{action} this resource"
    end
  end

  def current_user
    context[:current_user]
  end

  def current_org
    context[:current_org] || Current.organization
  end

  def org_scope(relation)
    Zealot::TenantScope.relation(relation, organization: current_org)
  end
end
