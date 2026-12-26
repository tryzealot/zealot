# frozen_string_literal: true

class Api::VersionController < Api::BaseController
  skip_after_action :verify_authorized, only: :index

  # GET /version
  def index
    render json: {
      version: Setting.version,
      vcs_ref: Setting.vcs_ref,
      build_date: Setting.build_date
    }
  end
end
