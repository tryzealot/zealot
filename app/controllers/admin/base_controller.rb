# frozen_string_literal: true

class Admin::BaseController < ApplicationController
  before_action :require_admin!

  private

  def require_admin!
    raise Pundit::NotAuthorizedError unless current_user&.admin?
  end
end
