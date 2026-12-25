# frozen_string_literal: true

# Adds reusable slug normalization, DNS-label format/length validation, and
# reserved-word rejection to a model with a `slug` column. Extra reserved words
# are consumer-owned:
#
#   include SlugValidatable
#   self.extra_reserved_slug_words = %w[members invitations]
#
# Consumers may also register process-wide extra reserved words through
# `Zealot::Slug.register_reserved_words`.
module SlugValidatable
  extend ActiveSupport::Concern

  included do
    class_attribute :extra_reserved_slug_words, instance_writer: false, default: []
    class_attribute :slug_max_length, instance_writer: false, default: Zealot::Slug::MAX_LENGTH

    before_validation :normalize_slug
    validate :validate_slug_format_and_length
    validate :validate_slug_not_reserved
  end

  class_methods do
    def slug_reserved_words
      (Zealot::Slug.reserved_words + Array(extra_reserved_slug_words))
        .filter_map { |word| Zealot::Slug.normalized(word) }
        .uniq
    end

    def slug_reserved_word?(value)
      candidate = Zealot::Slug.normalized(value)
      return false unless candidate

      slug_reserved_words.include?(candidate)
    end
  end

  private

  def normalize_slug
    self.slug = Zealot::Slug.normalize(slug) if slug.present?
  end

  def validate_slug_format_and_length
    return if slug.blank?

    value = slug.to_s
    max_length = self.class.slug_max_length
    if value.length > max_length
      errors.add(:slug, :too_long, count: max_length)
    elsif !Zealot::Slug.valid_format?(value)
      errors.add(:slug, :invalid)
    end
  end

  def validate_slug_not_reserved
    return if slug.blank?

    errors.add(:slug, :exclusion) if self.class.slug_reserved_word?(slug)
  end
end
