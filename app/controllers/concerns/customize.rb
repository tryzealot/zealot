# frozen_string_literal: true

module Customize
  extend ActiveSupport::Concern

  # Locale precedence, highest first. Every source is validated before it is
  # trusted; a candidate that does not resolve is skipped rather than honoured,
  # so an invalid `?locale=` falls through to the next source instead of raising.
  #
  #   1. explicit `locale` parameter
  #   2. the signed-in user's saved locale
  #   3. the `Accept-Language` header, highest weight first
  #   4. the administrator's configured site locale
  #   5. the application default
  #
  # For an anonymous visitor the header outranks the site locale: an
  # administrator setting a site language means "readable without switching",
  # not "prevent switching". See ADR-0011.
  def current_locale
    valid_locale(params[:locale]) ||
      valid_locale(saved_locale) ||
      locale_from_accept_language ||
      valid_locale(Setting.site_locale) ||
      I18n.default_locale
  end

  def switch_locale(&action)
    I18n.with_locale(current_locale, &action)
  end

  def switch_timezone(&action)
    return yield unless user_signed_in?

    Time.use_zone(current_user.timezone, &action)
  end

  private

  # Priority 2 is a *saved* preference, so only a signed-in account contributes
  # one. In guest mode `current_user` is a GuestUser whose `locale` is the site
  # locale; treating that as a saved preference would let the site locale
  # outrank the visitor's `Accept-Language` header, the inversion ADR-0011 §5
  # forbids. The API controllers that also include this concern have no guest
  # concept, so a present user there is always a real account.
  def saved_locale
    user = current_user
    return if user.nil?
    return if user.respond_to?(:guest?) && user.guest?

    user.locale
  end

  # Resolve a client-supplied tag to a supported locale. Matching is
  # case-insensitive and accepts either separator, and a tag with no exact match
  # resolves to the closest supported locale by language prefix:
  #
  #   ja / ja-JP / ja_JP / JA  -> ja
  #   en / en-GB               -> en
  #   zh / zh-TW / zh-HK       -> zh-CN
  def valid_locale(locale)
    return if locale.blank?

    available = I18n.available_locales.map(&:to_s)
    supported = available.index_by(&:downcase)
    target = normalize_locale_tag(locale)

    exact = supported[target]
    return exact.to_sym if exact

    language = target.split('-').first
    by_language = supported[language]
    return by_language.to_sym if by_language

    # `zh` is not a supported locale on its own, so every Chinese variant falls
    # to Simplified Chinese rather than to English.
    supported['zh-cn']&.to_sym if language == 'zh'
  end
  alias_method :vaild_locale, :valid_locale

  # First supported locale named by the `Accept-Language` header.
  def locale_from_accept_language
    return unless (tags = extract_locale_from_headers)

    tags.each do |tag|
      validated = valid_locale(tag)
      return validated if validated
    end

    nil
  end

  # Candidate tags from the `Accept-Language` header, best first. Entries
  # weighted `q=0` are excluded, not merely sorted last: `q=0` is how a client
  # states that it does not accept a language at all.
  def extract_locale_from_headers
    accept_language = request.env['HTTP_ACCEPT_LANGUAGE']
    return if accept_language.blank?

    accept_language.split(',').filter_map do |entry|
      tag, *parts = entry.split(';').map(&:strip)
      next if tag.blank?

      weight = 1.0
      parts.each { |part| weight = part.delete_prefix('q=').to_f if part.start_with?('q=') }
      next unless weight.positive?

      [tag, weight]
    end.sort_by { |_, weight| -weight }.map(&:first)
  end
  alias_method :extrace_locale_from_headers, :extract_locale_from_headers

  # Accept both separators and any casing: `ja_JP`, `ja-JP` and `JA` are the
  # same language tag, and clients send all three.
  def normalize_locale_tag(locale)
    locale.to_s.tr('_', '-').downcase
  end
end
