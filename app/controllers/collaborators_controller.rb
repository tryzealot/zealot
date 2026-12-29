# frozen_string_literal: true

class CollaboratorsController < ApplicationController
  include AppArchived

  before_action :set_app
  before_action :set_collaborator, only: %i[edit update destroy]

  # GET /apps/:app_id/collaborators
  def index
    @title = t('apps.show.collaborators')
    @collaborators = @app.collaborators.includes(:user)
    authorize @app, :show?
  end

  # GET /apps/:app_id/collaborators/new
  def new
    raise_if_app_archived!(@app)

    @title = t('.title')
    @collaborator = @app.collaborators.build
    authorize @collaborator
  end

  # POST /apps/:app_id/collaborators
  def create
    raise_if_app_archived!(@app)

    @collaborator = @app.collaborators.new(create_collaborator_params)
    authorize @collaborator

    @collaborator.owner = true if @app.collaborators.count.zero?
    return render :new, status: :unprocessable_entity unless validate_collaborator_org_role(@collaborator)
    return render :new, status: :unprocessable_entity unless @collaborator.save

    key = "#{@collaborator.user.username} #{t('collaborators.default.title')}"
    flash.now[:notice] = t('activerecord.success.create', key: key)
    respond_to do |format|
      format.html { redirect_to @app }
      format.turbo_stream
    end
  end

  # GET /apps/:app_id/collaborators/:id/edit
  def edit
    raise_if_app_archived!(@app)

    @title = t('.title')
  end

  # PATCH/PUT /apps/:app_id/collaborators/:id
  def update
    raise_if_app_archived!(@app)
    @collaborator.assign_attributes(update_collaborator_params)
    return render :edit, status: :unprocessable_entity unless validate_collaborator_org_role(@collaborator)
    return render :edit, status: :unprocessable_entity unless @collaborator.save

    notice = t('activerecord.success.update', key: t('collaborators.default.title'))
    flash.now[:notice] = notice
    respond_to do |format|
      format.html { redirect_to @app }
      format.turbo_stream
    end
  end

  # DELETE /apps/:app_id/collaborators/:id
  def destroy
    raise_if_app_archived!(@app)

    app = @collaborator.app
    @collaborator.destroy!

    notice = t('activerecord.success.destroy', key: t('collaborators.default.title'))
    flash.now[:notice] = notice
    respond_to do |format|
      format.html { redirect_to app }
      format.turbo_stream
    end
  end

  private

  def set_app
    @app = org_scope(App).find(params[:app_id])
  end

  def set_collaborator
    id = params.extract_value(:id)
    @collaborator = @app.collaborators.find_by(user_id: id) || @app.collaborators.find_by(id: id)
    raise ActiveRecord::RecordNotFound unless @collaborator

    authorize @collaborator
  end

  def create_collaborator_params
    params.require(:collaborator).permit(:user_id, :role)
  end

  def update_collaborator_params
    params.require(:collaborator).permit(:role)
  end

  # Extension seam for Pro multi-org: validates that a manual collaborator grant
  # elevates an organization member above their existing organization role.
  def validate_collaborator_org_role(_collaborator)
    true
  end
end
