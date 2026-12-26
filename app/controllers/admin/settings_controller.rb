# frozen_string_literal: true

class Admin::SettingsController < ApplicationController
  before_action :set_setting, only: %i[ edit update destroy ]
  after_action :clear_cache_value, only: %i[ update destroy ]

  def index
    @title = t('.title')
    @settings = Setting.site_configs
  end

  def edit
    authorize @setting

    @title = t('.title')
    @value = @setting.value_or_default
  end

  def update
    authorize @setting

    @title = t('.title')
    @value = setting_param[:value]
    @value = JSON.parse(@value) if setting_param[:type] == 'hash' || setting_param[:type] == 'array'

    if @setting.value != @value
      @setting.value = @value
      return render :edit, status: :unprocessable_entity unless @setting.save

      key = @setting.params[:restart_required] ? 
        'activerecord.success.update_and_restart' : 'activerecord.success.update'
      message = t(key, key: t("admin.settings.#{@setting.var}"))
      flash.now[:notice] = message
    else
      message = t('activerecord.errors.messages.same_value', key: t("admin.settings.#{@setting.var}"))
      flash.now[:alert] = message
    end

    respond_to do |format|
      format.html { admin_settings_path }
      format.turbo_stream
    end
  rescue JSON::ParserError
    @setting.errors.add(:value, :invaild_json)
    @value = setting_param[:value]
    return render :edit, status: :unprocessable_entity
  end

  def destroy
    authorize @setting
    @setting.destroy

    key = @setting.params[:restart_required] ? 
        'activerecord.success.reset_and_restart' : 'activerecord.success.reset'
    message = t(key, key: t("admin.settings.#{@setting.var}"))
    flash.now[:notice] = message
    respond_to do |format|
      format.html { admin_settings_path }
      format.turbo_stream
    end
  end

  private

  def set_setting
    @setting = Setting.find_or_default(var: params[:id])
  end

  def setting_param
    params.require(:setting).permit(:value, :type)
  end

  def clear_cache_value
    Rails.cache.delete(@setting.var)
    Rails.cache.delete('preset_schemes')
  end
end
