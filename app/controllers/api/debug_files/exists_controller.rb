# frozen_string_literal: true

class Api::DebugFiles::ExistsController < Api::BaseController
  before_action :validate_channel_key
  skip_after_action :verify_authorized, only: %i[version binary uuid]

  # GET /api/debug_files/exists/version
  def version
    determine_params!

    where_params = channel_params.merge(
      device_type: @channel.device_type
    )

    debug_file = @channel.app.debug_files.find_by(where_params)
    raise ActiveRecord::RecordNotFound, t('api.debug_files.download.default.not_found') unless debug_file

    render json: debug_file, serializer: Api::DebugFileSerializer
  end

  # GET /api/debug_files/exists/binary
  def binary
    checksum = params[:checksum]
    raise ActionController::ParameterMissing, 'checksum' if checksum.blank?

    debug_file = @channel.app.debug_files.find_by(checksum: checksum)
    raise ActiveRecord::RecordNotFound, t('api.debug_files.download.default.not_found') unless debug_file

    render json: debug_file, serializer: Api::DebugFileSerializer
  end

  # GET /api/debug_files/exists/uuid
  def uuid
    uuid = params[:uuid]
    raise ActionController::ParameterMissing, 'uuid' if uuid.blank?

    metadata = DebugFileMetadatum.joins(:debug_file).find_by(
      uuid: uuid,
      debug_files: { app_id: @channel.app.id }
    )
    raise ActiveRecord::RecordNotFound, t('api.debug_files.download.default.not_found') unless metadata

    render json: metadata.debug_file, serializer: Api::DebugFileSerializer
  end

  private

  def determine_params!
    return if (channel_params.key?(:release_version) && channel_params.key?(:build_version))

    raise ActionController::ParameterMissing, 'release_version, build_version'
  end

  def channel_params
    params.permit(:release_version, :build_version)
  end
end
