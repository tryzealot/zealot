# frozen_string_literal: true

class BackupPolicy < ApplicationPolicy
  def show?
    system_admin?
  end

  def perform?
    system_admin?
  end

  def enable?
    system_admin?
  end

  def disable?
    system_admin?
  end

  def download_archive?
    system_admin?
  end

  def destroy_archive?
    system_admin?
  end

  def cancel_job?
    system_admin?
  end

  def new?
    system_admin?
  end

  def create?
    system_admin?
  end

  def edit?
    system_admin?
  end

  def update?
    system_admin?
  end

  def destroy?
    system_admin?
  end

  class Scope < Scope
    def resolve
      scope.all
    end
  end
end
