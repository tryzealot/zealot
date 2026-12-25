# frozen_string_literal: true

class UserSerializer < ApplicationSerializer
  attributes :id, :username, :email, :locale, :appearance, :timezone
  attribute :role, if: -> { scope.admin? }

  # Developer is a legacy global value retained for Pro backfill/downgrade; the
  # API exposes it as member, never as an assignable role.
  def role
    object.normalized_role
  end
end
