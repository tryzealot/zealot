# frozen_string_literal: true

class Collaborator < ApplicationRecord
  include ImmutableOwnership

  self.table_name = 'apps_users'
  self.primary_key = %i[user_id app_id]

  immutable_ownership_keys :user_id, :app_id

  belongs_to :user
  belongs_to :app

  default_scope { order(owner: :desc, role: :desc) }

  after_save :invalidate_user_tokens_without_developer_capability
  after_destroy :invalidate_user_tokens_without_developer_capability

  enum :role, %i[member developer admin]

  validates :owner, inclusion: [true, false]
  validates :role, presence: true

  validate :one_owner_on_each_app, if: :owner_is_truth?

  def elevatable_to_developer?
    member? && !owner?
  end

  private

  def invalidate_user_tokens_without_developer_capability
    return unless user.respond_to?(:invalidate_personal_access_tokens_without_developer_capability!)

    user.invalidate_personal_access_tokens_without_developer_capability!
  end

  def one_owner_on_each_app
    collaborator = Collaborator.find_by(app: app, owner: true)
    return true if collaborator.blank? || collaborator.user_id == user_id
    return true if persisted? && collaborator.user_id == user_id_was

    errors.add(:owner, :unique)
  end

  def owner_is_truth?
    owner == true
  end
end
