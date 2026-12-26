# frozen_string_literal: true

class UdidController < ApplicationController
  include DeviceAttributes
  include Qrcode

  skip_before_action :authenticate_tenant_user!, only: %i[index qrcode install create show]
  skip_before_action :verify_authenticity_token, only: :create

  before_action :set_device_xml, only: :create
  before_action :set_apple_key, only: %i[edit update]
  before_action :set_device_metadata, only: %i[show edit update]
  before_action :render_profile, only: :install

  # GET /udid
  def index
    @title = t('udid.title')
  end

  # POST /udid/retrive
  def create
    redirect_to udid_url(
      udid: @device_attrs['UDID'],
      product: @device_attrs['PRODUCT'],
      serial: @device_attrs['SERIAL'],
      version: @device_attrs['VERSION']
    ), status: :moved_permanently
  end

  # GET /udid/:udid
  def show
  end

  # GET /udid/:udid/edit
  def edit
  end

  # PATCH /udid/:udid
  def update
    unless @device.update(device_params)
      return render :edit, status: :unprocessable_entity
    end

    if device_params[:sync_to_apple_key].to_i == 1
      @device.sync_devices_job(@apple_key.id)
    end

    if turbo_frame_request?
      logger.debug "[icyleaf] Turbo Frame request detected in UDID update action"
    else
      logger.debug "[icyleaf] Regular request detected in UDID update action"
    end

    response.set_header('Turbo-Frame', '_top') if turbo_frame_request?
    notice = t('activerecord.success.update', key: t('simple_form.labels.apple_key.devices'))
    redirect_to admin_apple_key_path(@apple_key.id), notice: notice, status: :see_other
  end

  # POST /udid/:udid/register
  def register
    apple_key = authorize_device_registration!
    new_device = register_device_on(apple_key)
    if new_device.errors.present?
      logger.debug "Register failed with errors: #{new_device.errors.full_messages}"
      error_message = new_device.errors.messages[:name].join(' / ')
      flash.now[:warn] = error_message if error_message.present?
      set_device_metadata
      return render :show, status: :unprocessable_entity
    end

    notice = t('activerecord.success.update', key: t('simple_form.labels.apple_key.devices'))
    redirect_to udid_path(params[:udid]), notice: notice, status: :see_other
  end

  # GET /udid/install
  def install
  end

  # GET /udid/qrcode
  def qrcode
    render_qrcode(udid_index_url)
  end

  private

  def render_profile
    enable_tls = params[:tls] == 'true'
    preview = params[:preview] == 'true'

    @udid = payload_uuid
    content_type = preview ? 'application/xml' : 'application/x-apple-aspen-config'
    profile_data = render_to_string(content_type: content_type, layout: false)
    unless enable_tls
      return render(plain: profile_data, content_type: content_type, layout: false)
    end

    signing_flags = OpenSSL::PKCS7::BINARY
    sigend = OpenSSL::PKCS7.sign(certificate, root_key, profile_data, [], signing_flags)
    render plain: sigend.to_der, content_type: content_type, layout: false
  end

  def set_device_xml
    body = request.body.read

    p7sign = OpenSSL::PKCS7.new(body)
    store = OpenSSL::X509::Store.new
    p7sign.verify(nil, store, nil, OpenSSL::PKCS7::NOVERIFY)

    @device_attrs = Plist.parse_xml(p7sign.data)
  end

  def set_device_metadata
    @title = t('udid.show.title')
    if action_name == 'show' && !can_manage_udid_devices?
      @device = nil
      @channels = nil
      @apple_keys = nil
      @all_apple_keys = []
      @channel_total = 0
      @release_total = 0
      @apple_key_total = 0
      @result = @device_status = :new_device
      return
    end

    @device = Device.find_by(udid: params[:udid])
    @channels = @device&.channels
    @apple_keys = @device&.apple_keys
    @all_apple_keys = AppleKey.all

    @channel_total = @channels&.count || 0
    @release_total = @device&.releases&.count || 0
    @apple_key_total = @all_apple_keys.size
    @result = device_status
  end

  def can_manage_udid_devices?
    user_signed_in? && policy(Device).show? && policy(AppleKey).show?
  end

  def device_status
    @device_status = if @apple_keys
                       :registered_device
                     elsif @all_apple_keys.size > 0
                       :new_register_device
                     else
                       :new_device
                     end
  end

  def set_apple_key
    @apple_key = AppleKey.find(params[:apple_key])
    authorize @apple_key
  end

  def authorize_device_registration!
    authorize Device, :create?
    apple_key = AppleKey.find(device_params[:apple_keys])
    authorize apple_key, :update?
    apple_key
  end

  def register_device_on(apple_key)
    platform = device_params[:platform].downcase.include?('iphone') ? 'IOS' : 'MAC_OS'
    name = device_params[:name].presence || ['Zealot', platform, SecureRandom.hex(4)].compact.join('-')
    apple_key.register_device(device_params[:udid], name, platform)
  end

  def device_params
    @device_params ||= params.require(:device).permit(:name, :udid, :platform, :apple_keys, :sync_to_apple_key)
  end
end
