# frozen_string_literal: true

class Api::Apps::VersionsController < Api::BaseController
  before_action :validate_channel_key
  skip_after_action :verify_authorized, only: %i[index show]

  # GET /api/apps/versions
  def index
    render json: @channel,
           serializer: Api::AppVersionsSerializer,
           page: params.fetch(:page, 1).to_i,
           per_page: params.fetch(:per_page, 10).to_i
  end

  # GET /api/apps/versions/:release_version
  #
  # The optional segment is kept for clients that append a release version.
  # The response is the same channel version page; the segment does not filter.
  def show
    index
  end
end
