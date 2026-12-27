# frozen_string_literal: true

class Api::AppsController < Api::BaseController
  include AppArchived

  before_action :validate_user_token
  before_action :set_app, only: %i[show update destroy]

  # GET /api/apps
  def index
    @apps = app_scopes
    @apps.present? ? authorize(@apps.first) : skip_authorization

    render json: @apps, each_serializer: Api::AppSerializer, include: 'schemes.channels'
  end

  # GET /api/apps/archived
  def archived
    @apps = scoped_apps(App.archived)
    @apps.present? ? authorize(@apps.first) : skip_authorization

    render json: @apps, each_serializer: Api::AppSerializer, include: 'schemes.channels'
  end

  # GET /api/apps/:id
  def show
    relationship = ['schemes.channels']
    relationship << 'collaborators' if policy(@app).update?

    render json: @app, serializer: Api::AppSerializer, include: relationship
  end

  # POST /api/apps
  def create
    @app = App.new(app_params)
    if @app.respond_to?(:organization_id=) && current_org.respond_to?(:persisted?) && current_org.persisted?
      @app.organization_id = current_org.id
    end
    authorize @app

    @app.save!
    @app.create_owner(current_user)

    render json: @app, serializer: Api::AppSerializer, include: 'schemes.channels', status: :created
  end

  # PUT /api/apps/:id
  def update
    raise_if_app_archived!(@app)

    @app.update!(app_params)
    render json: @app, serializer: Api::AppSerializer, include: 'schemes.channels'
  end

  # DELETE /api/apps/:id
  def destroy
    @app.destroy!
    render json: { message: 'OK' }
  end

  protected

  def app_scopes
    base = case params[:scope]
    when 'archived'
      App.archived
    when 'active'
      App.active
    else
      App.all
    end
    scoped_apps(base)
  end

  def scoped_apps(base)
    scope = if policy(App).manage? || organization_role_present?
              base
            elsif current_user.respond_to?(:apps)
              base.merge(current_user.apps)
            else
              App.none
            end
    scope = org_scope(scope)
    if Current.api_token&.app_scoped?
      scope = scope.where(id: Array(Current.api_token.permitted_app_ids))
    end
    scope
  end

  def organization_role_present?
    Zealot::Resolvers::RoleResolver.organization_role(
      user: current_user,
      organization: current_org
    ).present?
  end

  def set_app
    @app = org_scope(App).find(params[:id])
    authorize @app
  end

  def app_params
    @app_params ||= params.permit(:name)
  end
end
