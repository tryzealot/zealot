# frozen_string_literal: true

# Opts a model with a `slug` column into host-owned polymorphic slug aliases.
# Renaming the slug records the previous slug as an alias, reclaiming one of the
# record's own former slugs consumes that alias, and aliases point at the record
# rather than a frozen target.
module SlugAliased
  extend ActiveSupport::Concern

  include SlugValidatable

  included do
    has_many :slug_aliases, as: :sluggable, dependent: :destroy

    after_update :sync_slug_alias_history, if: :saved_change_to_slug?
    validate :validate_slug_alias_reservation
  end

  class_methods do
    def resolve_slug_alias(identifier, scope: all)
      SlugAlias.resolve(identifier, scope: scope, sluggable_type: polymorphic_name)
    end

    def slug_alias_taken?(value)
      SlugAlias.reserved?(value, sluggable_type: polymorphic_name)
    end
  end

  def reserve_slug_alias!(slug)
    normalized = Zealot::Slug.normalized(slug)
    return nil unless normalized
    return nil if normalized == self.slug.to_s

    slug_aliases.find_or_create_by!(slug: normalized)
  end

  def consume_slug_alias!(slug)
    normalized = Zealot::Slug.normalized(slug)
    return nil unless normalized

    alias_record = slug_aliases.find_by(slug: normalized)
    return nil unless alias_record

    alias_record.destroy!
    alias_record
  end
  alias_method :release_slug_alias!, :consume_slug_alias!

  def slug_alias?(slug)
    normalized = Zealot::Slug.normalized(slug)
    return false unless normalized

    slug_aliases.exists?(slug: normalized)
  end

  def former_slug_aliases
    slug_aliases.order(created_at: :asc)
  end

  def former_slugs
    former_slug_aliases.pluck(:slug)
  end

  private

  def validate_slug_alias_reservation
    return if slug.blank?

    conflict = SlugAlias.for_type(self.class).where(slug: slug.to_s)
    conflict = conflict.where.not(sluggable_id: id.to_s) if id.present?
    errors.add(:slug, :taken) if conflict.exists?
  end

  def sync_slug_alias_history
    previous_slug, current_slug = saved_change_to_slug
    consume_slug_alias!(current_slug) if current_slug.present?
    reserve_slug_alias!(previous_slug) if previous_slug.present? && previous_slug != current_slug
  end
end
