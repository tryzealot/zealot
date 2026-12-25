# frozen_string_literal: true

class Metadatum < ApplicationRecord
  belongs_to :release, optional: true
  belongs_to :user, optional: true
  # Teardowns uploaded inside an app keep that app, the rest only reach an app
  # through their release.
  belongs_to :app, optional: true

  validate :ownership_cannot_be_overwritten, on: :update

  enum :platform, {
    ios: 'ios',
    appletv: 'appletv',
    android: 'android',
    mobileprovision: 'mobileprovision',
    macos: 'macos',
    windows: 'windows',
    harmonyos: 'harmonyos'
  }

  alias_attribute :packet_name, :bundle_id

  # The teardown rows a visitor may see: their own uploads, uploads attached to
  # an app in `apps`, and uploads parsed from a release of one of those apps.
  # Callers pass the app scope that matches the page (the whole workspace or one
  # app) so the tenant boundary stays with the caller.
  scope :visible_to, ->(user, apps:) {
    return none unless user

    app_ids = apps.select(:id)
    release_ids = Release.where(
      channel_id: Channel.where(scheme_id: Scheme.where(app_id: app_ids).select(:id)).select(:id)
    ).select(:id)

    where(user_id: user.id)
      .or(where(app_id: app_ids))
      .or(where(release_id: release_ids))
  }

  paginates_per     50
  max_paginates_per 100

  def app
    super || release&.app
  end

  def assign_initial_ownership(user: nil, app: nil, release: nil, organization_id: nil)
    self.user = user if user.present? && user_id.blank?
    self.app = app if app.present? && app_id.blank?
    self.release = release if release.present? && release_id.blank?
    return unless organization_id.present? && respond_to?(:organization_id=) && self.organization_id.blank?

    self.organization_id = organization_id
  end

  private

  def ownership_cannot_be_overwritten
    attrs = %i[user_id app_id release_id]
    attrs << :organization_id if has_attribute?(:organization_id)

    attrs.each do |attr|
      next unless attribute_was(attr).present? && will_save_change_to_attribute?(attr)

      errors.add(attr, :immutable, message: 'cannot be overwritten once assigned')
    end
  end
end
