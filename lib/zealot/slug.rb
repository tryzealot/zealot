# frozen_string_literal: true

module Zealot
  # Shared, framework-free slug rules used by host models that opt into
  # `SlugValidatable` or `SlugAliased`. Consumers may register extra reserved
  # route words (for example an engine's own routes) without the host knowing
  # about them.
  module Slug
    MAX_LENGTH = 63
    DNS_LABEL_FORMAT = /\A[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?\z/

    # Host routes that already occupy the optional `(:org_slug)` path scope.
    # Keep this list in sync with `config/routes.rb`.
    RESERVED_WORDS = %w[
      admin api apps assets backups cable channels debug_files download
      graphql health jobs modals organizations pghero rails schemes
      services settings teardowns tools udid users versions vite-dev web_hooks
    ].freeze

    @extra_reserved_words = []

    class << self
      def normalize(value)
        value.to_s.parameterize
      end

      # The single normalized-slug helper. Callers that need a usable identifier
      # use this variant so an all-separator input is treated as absent.
      def normalized(value)
        candidate = normalize(value)
        candidate.empty? ? nil : candidate
      end

      def valid_format?(value)
        DNS_LABEL_FORMAT.match?(value.to_s)
      end

      def valid_length?(value, max_length: MAX_LENGTH)
        length = value.to_s.length
        length.positive? && length <= max_length
      end

      def valid?(value, max_length: MAX_LENGTH)
        valid_length?(value, max_length: max_length) && valid_format?(value)
      end

      def register_reserved_words(*words)
        @extra_reserved_words = extra_reserved_words | normalize_words(words)
      end

      def extra_reserved_words
        Array(@extra_reserved_words).dup
      end

      def reserved_words
        (RESERVED_WORDS + extra_reserved_words).uniq
      end

      def reserved?(value)
        candidate = normalized(value)
        return false unless candidate

        reserved_words.include?(candidate)
      end
      alias_method :reserved_word?, :reserved?

      private

      def normalize_words(words)
        Array(words).flatten.filter_map { |word| normalized(word) }.uniq
      end
    end
  end
end
