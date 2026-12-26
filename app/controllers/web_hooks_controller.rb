# frozen_string_literal: true

class WebHooksController < ApplicationController
  include AppArchived

  before_action :authenticate_user!
  before_action :set_channel
  before_action :set_web_hook, except: [:create]

  def create
    authorize @channel, :update?

    @web_hook = WebHook.new(web_hook_params.merge(channel_id: @channel.id))
    unless @web_hook.save
      return redirect_to_channel_url status: :see_other, alert: @web_hook.errors.full_messages.join(', ')
    end

    @channel.web_hooks << @web_hook

    flash.now[:notice] = t('activerecord.success.create', key: t('web_hooks.title'))
    redirect_to_channel_url 
  end

  def destroy
    authorize @channel, :update?
    @web_hook.destroy

    flash.now[:notice] = t('activerecord.success.destroy', key: t('web_hooks.title'))
    redirect_to_channel_url status: :see_other
  end

  def disable
    authorize @channel, :update?
    @channel.web_hooks.delete @web_hook

    flash.now[:notice] = t('admin.web_hooks.messages.success.disable')
    redirect_to_channel_url
  end

  def enable
    authorize @channel, :update?
    @web_hook.channels << @channel

    flash.now[:notice] = t('admin.web_hooks.messages.success.enable')
    redirect_to channel_url(@channel, anchor: 'enabled')
  end

  def test
    authorize @channel, :update?
    event = params[:event] || 'upload_events'
    AppWebHookJob.perform_later event, @web_hook, @channel, current_user.id

    flash.now[:notice] = t('admin.web_hooks.messages.success.test')
    redirect_to_channel_url
  end

  private

  def set_channel
    @channel = Channel.friendly.find(params[:channel_id])
    raise_if_app_archived!(@channel.app)
  end

  # The channel route may only touch hooks of this channel. `enable` is the one
  # exception: it takes a hook shared from another channel, but that channel
  # still has to belong to the same app.
  def set_web_hook
    @web_hook = WebHook.find(params[:id])
    raise ActiveRecord::RecordNotFound unless web_hook_reachable?
  end

  def web_hook_reachable?
    if action_name == 'enable'
      app_id = @channel.scheme.app_id
      return @web_hook.channels.any? { |channel| channel.scheme.app_id == app_id }
    end

    @channel.web_hooks.exists?(@web_hook.id)
  end

  def web_hook_params
    params.require(:web_hook).permit(
      :url, :body,
      :upload_events, :changelog_events, :download_events
    )
  end

  def redirect_to_channel_url(**options)
    redirect_to friendly_channel_overview_path(@channel), **options
  end
end
