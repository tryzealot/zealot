# frozen_string_literal: true

class TeardownsController < ApplicationController
  include AppListScope

  before_action :set_app
  before_action :set_metadata, only: %i[show destroy]

  def index
    @title = t('.title')
    page = params.fetch(:page, 1)
    per_page = params.fetch(:per_page, Setting.per_page)
    @metadata = metadata_scope.page(page).per(per_page).order(id: :desc)

    authorize @metadata if @metadata.present?
  end

  def show
    authorize @metadata

    # Workground for windows app: name or version is blank
    name = @metadata.name || @metadata.id
    version = @metadata.release_version
    version += " (#{@metadata.build_version})" if @metadata.build_version.present?

    @title = t('.title', name: name)
  end

  def new
    @title = t('.title')
    @metadata = Metadatum.new
    authorize @metadata
  end

  def create
    @title = t('.title')
    parse_app
  rescue => e
    logger.error "Teardown error: #{e}"
    flash.now[:alert] = case e
      when AppInfo::NotFoundError, ActiveRecord::RecordNotFound
        t('teardowns.messages.errors.not_found_file', message: e.message)
      when ActionController::RoutingError
        e.message
      when AppInfo::UnknownFormatError
        t('teardowns.messages.errors.not_support_file_type')
      when NoMethodError
        t('teardowns.messages.errors.failed_get_metadata')
      else
        Sentry.capture_exception e
        t('teardowns.messages.errors.unknown_parse', class: e.class, message: e.message)
      end

    render :new, status: :unprocessable_entity
  end

  def destroy
    authorize @metadata
    @metadata.destroy

    redirect_to teardowns_index_path_for, notice: t('activerecord.success.destroy', key: "#{t('teardowns.title')}")
  end

  private

  def set_app
    return if params[:app_id].blank?

    @app = org_scope(App).find(params[:app_id])
  end

  # Everything the visitor may see: the whole list for managers and guests,
  # their own uploads and the uploads of their apps otherwise.
  def metadata_scope
    scope = @app ? app_metadata : org_scope(Metadatum)
    return scope if sees_all_teardowns?
    return scope.none unless current_user
    return scope.none if current_user.guest?

    scope.visible_to(current_user, apps: app_list_base_scope)
  end

  # A System Admin, a guest-mode visitor, or anyone who may manage the current
  # app sees the entire scope. This is the effective role from the app policy,
  # not the legacy global `developer` role.
  def sees_all_teardowns?
    return true if guest_access_active?
    return policy(@app).update? if @app

    current_user.present? && policy(Metadatum).update?
  end

  # What belongs to the app: uploaded inside the app or parsed from a release
  # of one of its channels.
  def app_metadata
    Metadatum.where(app_id: @app.id)
      .or(Metadatum.where(release_id: Release.where(channel_id: @app.channel_ids)))
  end

  def set_metadata
    @metadata = org_scope(Metadatum).find(params[:id])
  end

  def parse_app
    unless file = teardown_params[:file]
      raise ActionController::RoutingError, t('teardowns.messages.errors.choose_supported_file_type')
    end

    metadata = TeardownService.new(file, organization: teardown_organization).call
    metadata.update_attribute(:user_id, current_user.id) if user_signed_in?
    metadata.update_attribute(:app_id, @app.id) if @app
    assign_teardown_organization(metadata)

    redirect_to teardown_path_for(metadata)
  end

  def teardown_organization
    app_org = @app.organization if @app&.respond_to?(:organization)
    return app_org if app_org.respond_to?(:persisted?) && app_org.persisted?

    current_org
  end

  def assign_teardown_organization(metadata)
    return unless metadata.respond_to?(:organization_id=)

    org = teardown_organization
    return unless org.respond_to?(:persisted?) && org.persisted?
    return if metadata.organization_id.present? && metadata.organization_id != org.id

    metadata.update_attribute(:organization_id, org.id)
  end

  def teardown_params
    params.require(:teardown).permit(:file)
  end

  def teardowns_index_path_for
    @app ? app_teardowns_path(@app) : teardowns_path
  end

  def teardown_path_for(metadata)
    @app ? app_teardown_path(@app, metadata) : teardown_path(metadata)
  end
end
