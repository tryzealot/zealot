# frozen_string_literal: true

module OrganizationDisplay
  def display_name
    return name unless default?

    # Host i18n fallbacks resolve a missing key before `default:` is used, so
    # disable them to guarantee the stored name as the fallback.
    I18n.t('organizations.default_name', default: name, fallback: false)
  end
end
