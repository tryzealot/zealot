# frozen_string_literal: true

class DevicePolicy < ApplicationPolicy
  def show?
    manage?
  end
end
