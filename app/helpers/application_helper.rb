# frozen_string_literal: true

module ApplicationHelper # rubocop:disable Metrics/ModuleLength
  def page_title(title)
    "#{title} - #{site_title}"
  end

  # Titles for pages inside the app context read "{app} · {entry}", where the
  # second half is the app sidebar entry that leads to the page. The document
  # title, the section heading and the sidebar then all read the same. Returns
  # the entry alone when there is no app context (e.g. the global debug files
  # list) so a global page keeps a plain title.
  def app_scoped_title(app, entry)
    [app&.name, entry].compact_blank.join(' · ')
  end

  def site_title
    Setting.site_title
  end

  def site_themes
    {
      light: current_user&.light_theme || Setting.site_light_theme,
      dark: current_user&.dark_theme || Setting.site_dark_theme
    }.to_json
  end

  def active_theme
    return current_user.light_theme if current_user&.appearance == 'light'
    return current_user.dark_theme if current_user&.appearance == 'dark'

    return Setting.site_light_theme if Setting.site_appearance == 'light'
    return Setting.site_dark_theme if Setting.site_appearance == 'dark'

    'auto'
  end

  def active_appearance
    current_user&.appearance || Setting.site_appearance
  end

  def new_or_create_route?
    current_page?(action: 'new') || current_page?(action: 'create') ||
    params[:action] == 'new' || params[:action] == 'create'
  end

  # True when the visitor may browse the public UI. Falls back to the warden-free
  # path because turbo stream broadcasts render this from a job, where
  # current_user and params are unavailable.
  def user_signed_in_or_guest_mode?(user = nil)
    # Auth pages (sign-in, sign-up, password, confirmation) never show the app
    # chrome. `current_user` returns a GuestUser when guest mode is on, which
    # would otherwise make `signed_in` true and bypass this exclusion, so the
    # devise check must come first.
    return false if devise_page?

    user ||= safe_current_user
    return true if user.present? && !(user.respond_to?(:guest?) && user.guest?)
    return true if safe_user_signed_in?

    guest_access_active?
  end

  # Views may render from a background broadcast where the controller's
  # Organizable helpers are unavailable; there the global switch is the only
  # context available, matching the old fallback.
  def guest_access_active?
    organization = respond_to?(:current_org) ? current_org : nil
    Zealot::Resolvers::GuestAccess.active?(organization: organization)
  rescue StandardError
    false
  end

  def safe_current_user
    current_user if respond_to?(:current_user)
  rescue Devise::MissingWarden
    nil
  end

  def safe_user_signed_in?
    user_signed_in? if respond_to?(:user_signed_in?)
  rescue Devise::MissingWarden
    false
  end

  ACCOUNT_CONTEXT_PATHS = %w[
    /users/edit
    /users/appearance
    /users/security
    /users/developer
  ].freeze

  ACCOUNT_CONTEXT_ACTIONS = %w[
    edit
    appearance
    security
    developer
    update
  ].freeze

  def devise_page?
    return false unless respond_to?(:params) && params.present? && params[:controller].present?

    contoller_name = params[:controller]
    return false if contoller_name == 'users/registrations' && ACCOUNT_CONTEXT_ACTIONS.include?(params[:action].to_s)

    contoller_name.start_with?('devise/') || contoller_name == 'users/registrations' ||
      contoller_name == 'users/confirmations' || contoller_name == 'users/sessions'
  end

  def sidebar_link_to(icon, path, text:, active_path: nil, active: nil, li_class: nil, link_class: nil, **options)
    active = active_class(active_path || path) if active.nil?
    active = 'd-menu-active' if active == true
    active = '' if active == false

    link_class = "d-is-drawer-close:d-tooltip d-is-drawer-close:d-tooltip-right py-2 #{active} #{link_class}"
    data = { tip: text }.merge(options.delete(:data) || {})
    tag.li(class: li_class) do
      link_to path, class: link_class.squish, data: data, **options do
        concat(tag.i(class: icon))
        concat(tag.span(text, class: 'text-base d-is-drawer-close:hidden'))
      end
    end
  end

  # Navigation for organization-member management. A System Admin may manage
  # every organization's members, so the global role read here is the allowed
  # System Admin check; everyone else gets the entry through a membership row.
  # This is not app authorization and never grants app write access.
  def can_manage_org_members?
    return false unless user_signed_in?
    return true if current_user.admin?

    if current_org.respond_to?(:organization_memberships)
      current_org.organization_memberships.where(user_id: current_user.id).exists?
    else
      true
    end
  end

  def organization_members_path(**options)
    if respond_to?(:members_path) && defined?(Zealot::Pro) && Zealot::Pro.enabled?(:multi_org)
      members_path(**options)
    else
      new_organization_path(org_slug: nil, **options)
    end
  end

  # True when the current request belongs to the Admin Console (/admin or any
  # /admin/* route, including mounted engine admin routes).
  def admin_context?
    path = (respond_to?(:request) ? request&.path_info : nil).to_s
    return true if path == '/admin' || path.start_with?('/admin/')

    respond_to?(:controller_path) && controller_path.to_s.start_with?('admin/')
  end

  # True when the current request belongs to User Account Settings
  # (/users/edit, /users/appearance, /users/security, /users/developer, or
  # PUT /users validation error re-renders). Never matches auth pages such as
  # sign-in, sign-up, or password reset.
  def account_context?
    path = (respond_to?(:request) ? request&.path_info : nil).to_s
    return true if ACCOUNT_CONTEXT_PATHS.include?(path) || path.start_with?('/users/developer/')

    return false unless respond_to?(:controller_path)

    return true if controller_path.to_s == 'users/personal_access_tokens'
    return false unless controller_path.to_s == 'users/registrations'

    action = respond_to?(:action_name) ? action_name.to_s : (respond_to?(:params) ? params[:action].to_s : '')
    ACCOUNT_CONTEXT_ACTIONS.include?(action)
  end

  def account_section_active?(section)
    case section.to_sym
    when :profile
      current_page?(edit_user_registration_path) ||
        (controller_path == 'users/registrations' && action_name == 'update' &&
          !%w[appearance security].include?(params[:section].to_s))
    when :appearance
      current_page?(user_appearance_path) ||
        (controller_path == 'users/registrations' && action_name == 'update' && params[:section].to_s == 'appearance')
    when :security
      current_page?(user_security_path) ||
        (controller_path == 'users/registrations' && action_name == 'update' && params[:section].to_s == 'security')
    when :developer
      current_page?(user_developer_path) || controller_path == 'users/personal_access_tokens'
    else
      false
    end
  end

  # Extension seam for additional form controls on the Developer PAT creation
  # form. Community Edition renders no extra partials; an engine may prepend a
  # helper module and append partial paths rendered with `{ form:, personal_access_token: }`.
  def developer_token_form_extension_partials
    []
  end

  # Extension seam for additional cards/sections on the Developer PAT list page.
  # Community Edition renders no extra partials; an engine may prepend a helper
  # module and append partial paths rendered below the token list.
  def developer_page_extension_partials
    []
  end

  # Extension seam for extra metadata badges on each token row on the Developer
  # page. Community Edition returns an empty array; an engine may prepend a
  # helper module and append hashes of the shape `{ label:, css_class: }`.
  def developer_token_row_badges(_token)
    []
  end

  # Extension seam for associated application details on the PAT detail page.
  # Community Edition returns an empty array; an engine may prepend a helper
  # module and append partial paths rendered with `{ token: }`.
  def developer_token_detail_extension_partials(_token)
    []
  end

  # Extension seam for counting accessible active apps for an unrestricted
  # token on the PAT detail page.
  def developer_token_accessible_apps_count(user)
    return 0 if user.blank?
    return App.active.count if user.admin?

    App.active.joins(:collaborators).where(collaborators: { user_id: user.id }).distinct.count
  end

  # Extension seam for the System Admin section. Community Edition has no
  # extra entries; an engine prepends a module and appends descriptors of the
  # shape `{ icon:, path:, text:, active: }` (`active` is optional and falls
  # back to the path). The block only renders for a System Admin, so an
  # extension never broadens who can see the admin navigation.
  def sidebar_admin_extension_links
    []
  end

  # Extension seam for bottom-pinned organization links in the Global context
  # sidebar. Community Edition has no extra entries; an engine prepends a module
  # and appends descriptors of the shape `{ icon:, path:, text:, active: }`
  # (`active` is optional and falls back to the path).
  def sidebar_org_footer_links
    []
  end

  # The app the current request belongs to, used to switch the sidebar to the app context.
  # Only persisted records qualify: `apps#new` and `#create` hold an unsaved @app,
  # which must not switch the sidebar (or build any URLs) for an app without an id.
  def current_nav_app
    return @current_nav_app if defined?(@current_nav_app)

    @current_nav_app = [
      @app, @scheme&.app, @channel&.scheme&.app, @debug_file&.app, @release&.channel&.scheme&.app
    ].compact.find(&:persisted?) || (params[:app_id].present? ? App.find_by(id: params[:app_id]) : nil)
  end

  # Breadcrumb trail for the current request. Controllers can pin it by setting
  # @breadcrumbs (see Breadcrumbable#set_app_breadcrumbs); otherwise it is derived
  # from the app/scheme/channel the current action loaded, so new pages get a trail
  # for free.
  def breadcrumbs
    @breadcrumbs || auto_breadcrumbs
  end

  def auto_breadcrumbs
    Breadcrumbable.build(
      app: @app || @debug_file&.app,
      scheme: @scheme,
      channel: @channel || @release&.channel,
      url: self
    )
  end

  def sidebar_presenter(app)
    @sidebar_presenter ||= SidebarPresenter.new(app: app, user: current_user)
  end

  def icon_link_to(icon, path, **options)
    link_options = options[:link]
    link_to(path, **link_options) do
      icon_options = options[:icon] || {}
      icon_options[:class] = "#{icon} #{icon_options[:class]}"
      concat(tag.i(**icon_options))

      text = options[:text]
      if block_given?
        text = yield
      end

      concat(text) if text.present?
    end
  end

  def button_link_to(title, url, icon = nil, **options)
    options[:class] = "d-btn #{options[:class]}"
    base_fontawesome = options.delete(:base_fa) || 'fa-solid'

    content = title
    if icon.present?
      content = tag.i(class: "#{base_fontawesome} fa-#{icon}")
      content += title
    end

    link_to content, url, **options
  end

  # Return active class if current page matches any of the link paths
  def active_class(link_paths, class_name = 'd-menu-active')
    link_paths = [ link_paths ] if link_paths.is_a?(String)

    is_current = false
    link_paths.each do |link|
      if current_page?(link)
        is_current = true
        break
      end
    end

    is_current ? class_name : ''
  end
  
  def platform_name(platform)
    case platform.downcase
    when 'ios'
      'iOS'
    when 'appletv'
      'Apple TV'
    when 'iphone'
      'iPhone'
    when 'ipad'
      'iPad'
    when 'universal'
      'Universal'
    when 'android'
      'Android'
    when 'macos'
      'macOS'
    when 'linux'
      'Linux'
    when 'windows'
      'Windows'
    when 'harmonyos'
      'HarmonyOS'
    else
      platform
    end
  end

  def device_name(device)
    case device.downcase.to_sym
    when AppInfo::Device::Apple::IPHONE
      'iPhone'
    when AppInfo::Device::Apple::IPAD
      'iPad'
    when AppInfo::Device::Apple::UNIVERSAL
      'Universal'
    when AppInfo::Device::Apple::APPLETV
      'tvOS'
    when AppInfo::Device::Google::PHONE
      'Phone'
    when AppInfo::Device::Google::WATCH
      'Watch'
    when AppInfo::Device::Google::TELEVISION
      'TV'
    when AppInfo::Device::Google::TABLET
      'Tablet'
    when AppInfo::Device::Google::AUTOMOTIVE
      'Automotive'
    when AppInfo::Device::Microsoft::WINDOWS
      'Windows'
    when AppInfo::Device::Apple::MACOS
      'macOS'
    when AppInfo::Device::Huawei::DEFAULT
      'HarmonyOS'
    when AppInfo::Device::Huawei::PHONE
      'Phone'
    when AppInfo::Device::Huawei::TABLET
      'Tablet'
    when AppInfo::Device::Huawei::TV
      'TV'
    when AppInfo::Device::Huawei::WEARABLE
      'Wearable'
    when AppInfo::Device::Huawei::CAR
      'Car'
    when AppInfo::Device::Huawei::TWO_IN_ONE
      '2-in-1'
    else device
    end
  end

  # iOS build type
  def release_type_name(release_type)
    case release_type.downcase.to_sym
    when :adhoc
      'AdHoc'
    else
      release_type.capitalize
    end
  end

  def github_repo_commit(ref)
    "#{Setting.repo_url}/commit/#{ref}"
  end

  # The docs site publishes English and Simplified Chinese only. The app's
  # `zh-CN` locale maps to Docusaurus' `zh-Hans` path; any other application
  # locale lands on the English page instead of a broken route.
  DOCS_LOCALE_PREFIXES = { 'zh-CN' => '/zh-Hans' }.freeze

  def pro_upgrade_url
    "#{docs_origin}#{docs_locale_prefix}/pro?#{pro_upsell_campaign('pro-upsell')}"
  end

  # The direct pricing link carries its own campaign so in-app visitors who
  # skip the landing page stay distinguishable from the /pro funnel.
  def pro_pricing_url
    "#{docs_origin}#{docs_locale_prefix}/pricing?#{pro_upsell_campaign('pro-upsell-direct')}"
  end

  def docs_origin
    'https://zealot.ews.im'
  end

  def docs_locale_prefix
    DOCS_LOCALE_PREFIXES.fetch(I18n.locale.to_s, '')
  end

  # Returns a locale-aware URL to the Zealot documentation site.
  def zealot_docs_url(path = '/')
    normalized_path = path.start_with?('/') ? path : "/#{path}"
    locale_prefix = I18n.locale.to_s == 'ja' ? '/ja' : docs_locale_prefix
    "#{docs_origin}#{locale_prefix}#{normalized_path}"
  end

  def pro_upsell_campaign(name)
    "utm_source=zealot-ce&utm_medium=in-app&utm_campaign=#{name}"
  end

  def powered_by
    safe_join([
      'Powered by', 
      link_to('Zealot', 'https://zealot.ews.im')
    ], ' ')
  end

  def zealot_version
    link_to Setting.version_info(suffix: true), Setting.repo_url
  end

  def show_api
    return unless openapi_endpoints_enabled?

    locale = current_user&.locale || I18n.default_locale
    I18n.with_locale(locale) do
      # FIXME: patch to switch locale with hard-code
      language = I18n.t(locale, scope: 'settings.site_locale', default: :en)
      append_path = "/index.html?urls.primaryName=#{language}"

      link_to 'API', "#{api_openapi_ui_path}#{append_path}", target: '_blank'
    end
  end

  def openapi_endpoints_enabled?
    Rails.application.routes.named_routes.key?(:api_openapi_ui) && Setting.show_footer_openapi_endpoints
  end

  def drawer_status
    default_status = mobile_device? ? 'closed' : 'open'
    cookies.fetch(drawer_status_key, default_status) == 'open'
  end

  def drawer_status_key
    'zealot-drawer-status'
  end
  def mobile_device?
    request.user_agent&.match?(/Mobile|webOS|iPhone|iPad|iPod|Android|BlackBerry|IEMobile|Opera Mini/i)
  end

  def app_scope_page?
    @breadcrumbs.present? #&& @breadcrumbs.first[:type] == :app
  end
end
