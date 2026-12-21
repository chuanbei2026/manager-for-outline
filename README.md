# Manager for Outline

> ### ⚠️ Unofficial — community project
> This is an independent, third-party app. It is **not** the official *Outline
> Manager*, and is **not affiliated with, endorsed by, or sponsored by the
> [Outline Foundation](https://getoutline.org/) or Jigsaw**. "Outline" is a
> trademark of the Outline Foundation; this is an Outline-compatible tool that
> uses the name only to say what it works with, following the Foundation's
> [brand guidelines](https://github.com/OutlineFoundation/outline-brand).

A native iOS client for managing your own [Outline](https://getoutline.org/) VPN
servers from your phone. It does the same management tasks as the official
**Outline Manager** desktop app — connect to a server you deployed with the
official [getoutline.org/get-started](https://getoutline.org/get-started/#step-1)
guide using its management key, then create and manage access keys, set data
limits, and watch usage.

> **This is just a client — nothing more.** It adds no server, backend, account,
> sign-in, analytics, or tracking, and no proprietary logic of its own. It only
> speaks the official, open-source Outline (Shadowbox) management API to a server
> you already run, and keeps your management key in the iOS Keychain on your
> device. Everything it does, the official Outline Manager already does; this just
> puts it on your phone.

## What it does

Reproduces the management features of Outline Manager:

- **Add a server** by pasting its management config (`{"apiUrl":…,"certSha256":…}`),
  with TLS pinned to the server's self-signed certificate by its SHA-256 fingerprint.
- **Access keys** — list with per-key data usage, create, rename, delete.
- **Share a key** — copy the `ss://` link or show a QR code for a client to scan.
- **Data limits** — a per-key limit, and a server-wide default limit.
- **Server settings** — rename the server, set the hostname and port used for new
  keys, toggle anonymous metrics sharing, view server info.

The app is organised into three tabs — **Servers** (your servers, each with a
pick-your-own robot avatar), **Instructions** (a plain-language how-to), and
**Dashboard** (keys and usage totalled across every server). Screens read from a
local cache so they open instantly, then refresh on their own: on appear, when
the app returns to the foreground, and quietly every 30 seconds while visible.

**Try it without a server:** tap *Try a demo server* for a built-in demo backed by
in-memory sample data — every screen works, nothing leaves your device, no real
server or credentials needed.

Out of scope (for now): provisioning a brand-new cloud server (the DigitalOcean /
GCP OAuth flow in the desktop Manager). This app manages servers that already
exist.

## Architecture

| Layer | Where | Notes |
|---|---|---|
| Core logic (UI-free) | `Packages/OutlineManagerCore` | Models, `OutlineManaging` protocol with the real `OutlineAPIClient` (every management endpoint) and an in-memory `MockOutlineClient` (the demo), `CertPinningDelegate` (SHA-256 TLS pinning), `ManagementConfig` parsing, `KeychainServerStore`, `ByteFormat`. Has unit tests (`swift test`). |
| App (SwiftUI, iOS 17+) | `App/` | `RootTabView` (the three tabs), `ServerListView` / `AddServerView`, `ServerDetailView`, `AccessKeyDetailView`, `ServerSettingsView`, `InstructionsView`, `DashboardView`, `RobotAvatar` (vector avatars), and `ServerCache` (the on-disk snapshot cache). |
| Icon | `design/icon/` | `make_icon.swift` / `icon-b.svg` render the app icon. |

Server management keys (full control of the VPN server) are stored in the
**Keychain**, never in plain preferences, and are sent only to the server they
belong to. If you find a security issue, please report it privately via the
repository's GitHub issues rather than disclosing it publicly.

## Building

The Xcode project is generated from `project.yml` — never hand-edit it.

```sh
xcodegen generate
xcodebuild -scheme ManagerForOutline -destination 'platform=iOS Simulator,name=iPhone 17 Pro' CODE_SIGNING_ALLOWED=NO build
```

Core tests:

```sh
cd Packages/OutlineManagerCore && swift test
```

## License

[MIT](LICENSE) © chuanbei2026.

This app is an **independent reimplementation and contains no source code from the
official Outline project**: its own original code is released under MIT, while the
official **Outline** project — owned and maintained by the
[Outline Foundation](https://getoutline.org/), licensed Apache-2.0 — is a separate
work. It is an **unofficial, Outline-compatible** tool, **not affiliated with,
endorsed by, or sponsored by the Outline Foundation or Jigsaw**, built in
appreciation of the open-source Outline project and following the Foundation's
[brand guidelines](https://github.com/OutlineFoundation/outline-brand). "Outline"
and related marks belong to the Outline Foundation; this project claims no rights
to them and uses the name only to describe what it is compatible with.
