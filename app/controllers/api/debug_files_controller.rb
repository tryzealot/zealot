# frozen_string_literal: true

class Api::DebugFilesController < Api::BaseController
  before_action :validate_user_token, only: %i[create show update destroy]
  before_action :validate_channel_key, only: %i[index create]
  before_action :set_debug_file, only: %i[show update destroy]
  skip_after_action :verify_authorized, only: :index

  # GET /api/debug_files
  def index
    @debug_files = DebugFile.where(app: @channel.app)
                            .where(device_type: @channel.device_type)
                            .page(params.fetch(:page, 1))
                            .per(params.fetch(:per_page, Setting.per_page))
                            .order(id: :desc)
    render json: @debug_files, each_serializer: Api::DebugFileSerializer
  end

  # GET /api/debug_files/:id
  def show
    render json: @debug_file, serializer: Api::DebugFileSerializer
  end

  # POST /api/debug_files/upload
  def create
    @debug_file = DebugFile.new(debug_file_params)
    @debug_file.app = @channel.app
    @debug_file.device_type = @channel.device_type
    authorize @debug_file

    if @debug_file.save
      DebugFileTeardownJob.perform_later(@debug_file.id, current_user&.id)
      render json: @debug_file, serializer: Api::DebugFileSerializer, status: :created
    else
      render json: @debug_file.errors, status: :unprocessable_entity
    end
  end

  # PUT /api/debug_files/:id
  def update
    @debug_file.update!(debug_file_params)
    render json: @debug_file, serializer: Api::DebugFileSerializer, status: :ok
  rescue
    render json: @debug_file.errors, status: :unprocessable_entity
  end

  # DELETE /api/debug_files/:id
  def destroy
    @debug_file.destroy
    render json: { message: 'OK' }
  end

  protected

  def set_debug_file
    @debug_file = org_scope(DebugFile).find(params[:id])
    authorize @debug_file
  end

  def debug_file_params
    params.permit(
      :release_version, :build_version, :file
    )
  end
end
