# frozen_string_literal: true

class AppleKeyPolicy < ApplicationPolicy
  def show?
    manage?
  end

  def sync_devices?
    manage?
  end

  def private_key?
    manage?
  end

  class Scope < Scope
    def resolve
      scope.all
    end
  end
end
