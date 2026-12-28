<div align="center">
  <a href="https://www.producthunt.com/posts/zealot?utm_source=badge-featured&utm_medium=badge&utm_souce=badge-zealot" target="_blank"><img src="https://api.producthunt.com/widgets/embed-image/v1/featured.svg?post_id=322207&theme=light" style="width: 250px; height: 54px" width="250" height="54" alt="Zealot on Product Hunt" /></a>

  <h1>Zealot</h1>

  <p>
    <a href="./README.md">English</a> •
    <strong>简体中文</strong>
  </p>

  <h4>
    开源自部署的移动与桌面应用分发平台，无缝接入任意 CI/CD 流程。
    <br />
    集中完成构建上传、安装包元数据解析、测试渠道与 iOS 设备管理，以及面向测试人员的自动化分发。
  </h4>

  <a href="https://zealot.ews.im/zh-Hans/docs/user-guide/changelog">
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
    <a href="https://zealot.ews.im/zh-Hans/docs/self-hosted">自部署</a> •
    <a href="https://zealot.ews.im/zh-Hans/docs/developer-guide/api">API 接口</a> •
    <a href="https://zealot.ews.im/zh-Hans/docs/developer-guide">开发者资源</a> •
    <a href="https://zealot.ews.im/zh-Hans/docs/user-guide">用户使用手册</a> •
    <a href="https://zealot.ews.im/zh-Hans/pro">Zealot Pro</a>
  </div>
</div>

<br />

![Zealot Showcase](https://github.com/tryzealot/docs/blob/main/static/img/7/zh-Hans/showcase-light.png#gh-light-mode-only)
![Zealot Showcase](https://github.com/tryzealot/docs/blob/main/static/img/7/zh-Hans/showcase-dark.png#gh-dark-mode-only)

## 特性

- 🌏 **多平台应用托管**：支持 iOS（`.ipa`）、Android（`.apk` / `.aab`，支持 APK v2/v3 签名校验）、macOS、Windows、Linux 及鸿蒙（HarmonyOS）安装包。
- 🗄 **类型与渠道管理**：按**类型（Scheme）**（如 Debug、Release、Beta）和**渠道（Channel）**（如 iOS、Android）组织发布流，每个渠道拥有独立的 **Channel Key** 供 CI 上传使用。
- 💥 **安装包解析与调试文件**：深度解析 iOS、Android 与 macOS 安装包元数据及描述文件，并按平台分组管理 dSYM / ProGuard 调试文件。
- 📱 **iOS 测试设备管理**：通过 App Store Connect API 自动同步测试设备，并支持一键注册新设备 UDID。
- 🧑‍💻 **丰富开发者套件**：提供支持细粒度权限范围（`api:read`、`api:write`、`graphql:read`、`graphql:write`）的 **Personal Access Token**、REST / GraphQL API，以及 [iOS SDK][zealot-ios-sdk]、[Android SDK][zealot-android-sdk] 和 [fastlane 插件][fastlane-plugin-zealot]。
- 🚨 **事件通知与 WebHook**：内置可自定义 WebHook，支持失败重试与异常通知，轻松接入各类通知服务。
- 🌑 **全新界面与多语言**：基于 Ruby 4 / Rails 8.1 与 Tailwind CSS + daisyUI 打造，支持亮/暗主题切换、应用上下文多级侧边栏、管理控制台（Admin Console），以及简体中文、英文和日文界面。
- 🔑 **多架构部署与第三方登录**：提供 `amd64`/`arm64` Docker 镜像、定时备份调度，支持飞书、GitLab、GitHub、Google、LDAP 和 OIDC 一键登录。

## 社区版与 Zealot Pro

- **社区版（CE）**：基于 MIT 协议开源，提供单个隐式 `Default` 工作空间与应用级协作者权限管理。
- **[Zealot Pro](https://zealot.ews.im/zh-Hans/pro)**：商业扩展版本，提供多组织隔离工作空间、组织级角色体系（`member`、`developer`、`admin`、`owner`）、组织别名/子域名路由、MCP Server 集成以及高性能原生安装包解析引擎。

## 在线演示

- 演示地址：https://tryzealot.ews.im
- 中文账户：`cn_admin@zealot.com` / `ze@l0t`
- English Account：`en_admin@zealot.com` / `ze@l0t`

> **注意**：演示服务中的数据每日都会重新初始化，请勿上传敏感或未授权的应用包，不对用户上传的应用承担任何法律风险，后果自负。

## 成为捐赠者

<table>
  <tr>
    <td align="center">
      <a href="https://afdian.com/a/icyleaf">
        <img src="https://afdian.com/static/img/icons/android-chrome-192x192.png" height="46" width="46" alt="爱发电" title="使用爱发电赞助" />
      </a><br />
      <sub>爱发电捐赠</sub>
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

## 开发统计

![Alt](https://repobeats.axiom.co/api/embed/caba5e356c0e8258d395aaa9f70fec475a2eb643.svg "Repobeats analytics image")

## 发布协议

[MIT][mit-link]

[zealot-ios-sdk]: https://github.com/tryzealot/zealot-ios
[zealot-android-sdk]: https://github.com/tryzealot/zealot-android
[fastlane-plugin-zealot]: https://github.com/tryzealot/fastlane-plugin-zealot
[mit-link]: https://github.com/tryzealot/zealot/blob/develop/LICENSE
