# frozen_string_literal: true

class CollaboratorPolicy < ApplicationPolicy
  def index?
    record_in_org? && api_token_allows_record_app? && manage?
  end

  def show?
    record_in_org? && api_token_allows_record_app? && manage?
  end

  def new?
    record_in_org? && api_token_allows_record_app? && admin?
  end

  def create?
    record_in_org? && api_token_allows_record_app? && admin?
  end

  def edit?
    record_in_org? && api_token_allows_record_app? && admin?
  end

  def update?
    record_in_org? && api_token_allows_record_app? && admin?
  end

  def destroy?
    record_in_org? && api_token_allows_record_app? && admin?
  end

  class Scope < Scope
    def resolve
      scope.all
    end
  end
end
