<div align="center">
  <a href="https://www.producthunt.com/posts/zealot?utm_source=badge-featured&utm_medium=badge&utm_souce=badge-zealot" target="_blank"><img src="https://api.producthunt.com/widgets/embed-image/v1/featured.svg?post_id=322207&theme=light" style="width: 250px; height: 54px" width="250" height="54" alt="Zealot on Product Hunt" /></a>

  <h1>Zealot</h1>

  <p>
    <strong>English</strong> •
    <a href="./README.zh-Hans.md">简体中文</a>
  </p>

  <h4>
    Self-hosted mobile and desktop app distribution for your CI/CD pipeline.
    <br />
    Upload builds, inspect package metadata, manage test channels and iOS devices, and distribute releases to testers—all in one place.
  </h4>

  <a href="https://zealot.ews.im/docs/user-guide/changelog">
    <img alt="release" src="https://img.shields.io/github/v/release/tryzealot/zealot?include_prereleases" />
  </a>
  <a href="https://ghcr.io/tryzealot/zealot">
    <img alt="docker pulls" src="https://img.shields.io/docker/pulls/tryzealot/zealot.svg" />
  </a>
  <a href="https://t.me/+csa3Y2KOx44wMGRl">
    <img alt="chat on telegram" src="https://img.shields.io/badge/chat-on%20telegram-important.svg" />
  </a>
  <a title="Crowdin" target="_blank" href="https://crowdin.com/project/zealot">
    <img alt="Crowdin" src="https://badges.crowdin.net/zealot/localized.svg" />
  </a>
  <a href="https://github.com/tryzealot/zealot/blob/develop/LICENSE">
    <img alt="license" src="https://img.shields.io/github/license/tryzealot/zealot" />
  </a>

  <div>
    <a href="https://zealot.ews.im/docs/self-hosted">Install</a> •
    <a href="https://zealot.ews.im/docs/developer-guide/api">REST API</a> •
    <a href="https://zealot.ews.im/docs/developer-guide">Developer Guide</a> •
    <a href="https://zealot.ews.im/docs/user-guide">User Guide</a> •
    <a href="https://zealot.ews.im/pro">Zealot Pro</a>
  </div>
</div>

<br />

![Zealot Showcase](https://github.com/tryzealot/docs/blob/main/static/img/7/showcase-light.png#gh-light-mode-only)
![Zealot Showcase](https://github.com/tryzealot/docs/blob/main/static/img/7/showcase-dark.png#gh-dark-mode-only)

## Features

- 🌏 **Cross-platform hosting**: Distribute iOS (`.ipa`), Android (`.apk` / `.aab` with APK signature scheme v2/v3 verification), macOS, Windows, Linux, and HarmonyOS app.
- 🗄 **Scheme & Channel management**: Organize releases by **Schemes** (e.g., Debug, Release, Beta) and **Channels** (e.g., iOS, Android), each with a dedicated **Channel Key** for CI uploads.
- 💥 **Package Teardown & Debug Files**: Inspect internal metadata and provisioning profiles for iOS, Android, and macOS app, and manage dSYM / ProGuard debug files grouped by platform.
- 📱 **iOS device management**: Sync iOS test devices and register new UDIDs directly with App Store Connect.
- 🧑‍💻 **Developer toolkit & scoped APIs**: Automate with REST and GraphQL APIs using scoped **Personal Access Tokens** (`api:read`, `api:write`, `graphql:read`, `graphql:write`), plus [iOS SDK][zealot-ios-sdk], [Android SDK][zealot-android-sdk], and [fastlane plugin][fastlane-plugin-zealot].
- 🚨 **Webhooks & notifications**: Send release notifications to any external service with configurable Webhooks, retry support, and failure alerts.
- 🌑 **Modern UI & localization**: Built on Ruby 4 / Rails 8.1 with Tailwind CSS and daisyUI—featuring light/dark themes, an app-aware multi-level sidebar, Admin Console, and English / Simplified Chinese / Japanese locales.
- 🔑 **Multi-architecture & SSO**: Production Docker images for `amd64`/`arm64`, scheduled backups, and third-party login via Lark/Feishu, GitLab, GitHub, Google, LDAP, and OIDC.

## Community Edition & Zealot Pro

- **Community Edition (CE)**: Open-source, MIT-licensed core with a single implicit `Default` workspace and per-app collaborator roles.
- **[Zealot Pro](https://zealot.ews.im/pro)**: Commercial extension adding multi-organization workspaces, organization-level roles (`member`, `developer`, `admin`, `owner`), slug/subdomain routing, MCP Server integration, and a high-performance native app parsing engine.

## Online Demo

- URL: https://tryzealot.ews.im
- English Account: `en_admin@zealot.com` / `ze@l0t`
- Chinese Account: `cn_admin@zealot.com` / `ze@l0t`

> **Note**: Demo data is reset daily. Do not upload sensitive or unauthorized builds; you are solely responsible for any files uploaded to the demo instance.

## Sponsors & Donations

<table>
  <tr>
    <td align="center">
      <a href="https://afdian.com/a/icyleaf">
        <img src="https://afdian.com/static/img/icons/android-chrome-192x192.png" height="46" width="46" alt="Afdian" title="Sponsor on Afdian" />
      </a><br />
      <sub>Afdian</sub>
    </td>
    <td align="center">
      <a href="https://github.com/sponsors/icyleaf">
        <img src="https://camo.githubusercontent.com/369f5e3f574fd9693f5b1b6e193eb5211827ccacd0eec91ede06f7574e20f0c7/68747470733a2f2f6769746875622e6769746875626173736574732e636f6d2f696d616765732f6d6f64756c65732f736974652f73706f6e736f72732f6c6f676f2d6d6f6e612e737667" width="46" height="46" alt="GitHub Sponsors" title="Become a GitHub Sponsor" />
      </a><br />
      <sub>GitHub Sponsors</sub>
    </td>
    <td align="center">
      <a href="https://buymeacoffee.com/icyleaf">
        <img src="https://studio.buymeacoffee.com/assets/img/bmc-meta-new/new/apple-icon-120x120.png" height="46" width="46" alt="Buy Me A Coffee" title="Buy Me A Coffee" />
      </a><br />
      <sub>Buy Me A Coffee</sub>
    </td>
  </tr>
</table>

## Development Analytics

![Alt](https://repobeats.axiom.co/api/embed/caba5e356c0e8258d395aaa9f70fec475a2eb643.svg "Repobeats analytics image")

## License

[MIT][mit-link]

[zealot-ios-sdk]: https://github.com/tryzealot/zealot-ios
[zealot-android-sdk]: https://github.com/tryzealot/zealot-android
[fastlane-plugin-zealot]: https://github.com/tryzealot/fastlane-plugin-zealot
[mit-link]: https://github.com/tryzealot/zealot/blob/develop/LICENSE
