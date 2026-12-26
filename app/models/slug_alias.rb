# frozen_string_literal: true

# Host-owned polymorphic alias mapping a former slug to the record that used to
# own it. Uniqueness is scoped to polymorphic type plus slug so different record
# types may use the same identifier independently.
class SlugAlias < ApplicationRecord
  class Resolution
    attr_reader :record, :alias_record, :identifier

    def initialize(record: nil, alias_record: nil, identifier: nil)
      @record = record
      @alias_record = alias_record
      @identifier = identifier
    end

    def found?
      !record.nil?
    end

    def aliased?
      !alias_record.nil?
    end

    def current?
      found? && !aliased?
    end
  end

  belongs_to :sluggable, polymorphic: true

  before_validation :normalize_slug
  validates :slug, presence: true
  validates :slug, uniqueness: { scope: :sluggable_type }

  scope :for_type, ->(type) { where(sluggable_type: SlugAlias.type_name_for(type)) }

  class << self
    def type_name_for(type)
      return nil if type.nil?
      return type.polymorphic_name.to_s if type.respond_to?(:polymorphic_name)

      model = model_for(type)
      return model.polymorphic_name.to_s if model&.respond_to?(:polymorphic_name)

      type.to_s
    end
    # Resolves an identifier against the record's current slug/subdomain first
    # and falls back to an alias. `scope` is the active relation records should
    # be looked up in; an alias whose target is outside that scope is ignored.
    def resolve(identifier, scope:, current_attributes: %i[slug subdomain], sluggable_type: nil)
      normalized = Zealot::Slug.normalized(identifier)
      return Resolution.new(identifier: normalized) unless normalized

      type = type_name_for(sluggable_type || scope)
      record = find_current(scope, normalized, current_attributes)
      return Resolution.new(record: record, identifier: normalized) if record

      alias_record = for_type(type).find_by(slug: normalized) if type.present?
      return Resolution.new(identifier: normalized) unless alias_record

      target = active_target(scope, alias_record)
      return Resolution.new(identifier: normalized) unless target

      Resolution.new(record: target, alias_record: alias_record, identifier: normalized)
    end

    def reserved?(slug, sluggable_type: nil)
      normalized = Zealot::Slug.normalized(slug)
      return false unless normalized

      relation = where(slug: normalized)
      relation = relation.for_type(sluggable_type) if sluggable_type.present?
      relation.exists?
    end

    def slug_aliased?(record, slug)
      return false unless record
      return false unless record.respond_to?(:id) && record.id.present?

      normalized = Zealot::Slug.normalized(slug)
      return false unless normalized

      for_type(record.class)
        .where(sluggable_id: record.id.to_s, slug: normalized)
        .exists?
    end

    private

    # One inference helper backs both the polymorphic type name and the model
    # used for column/primary-key lookups.
    def model_for(source)
      return source if source.is_a?(Class)
      return source.klass if source.respond_to?(:klass) && source.klass.is_a?(Class)

      nil
    end

    def find_current(scope, value, attributes)
      model = model_for(scope)
      columns = model.respond_to?(:column_names) ? model.column_names : []
      attributes.each do |attribute|
        name = attribute.to_s
        next unless columns.include?(name)

        record = scope.find_by(name => value)
        return record if record
      end
      nil
    end

    def active_target(scope, alias_record)
      target = alias_record.sluggable
      return nil unless target

      model = model_for(scope)
      primary_key = model&.primary_key || 'id'
      scope.find_by(primary_key => target.id)
    end
  end

  private

  def normalize_slug
    self.slug = Zealot::Slug.normalize(slug) if slug.present?
  end
end
