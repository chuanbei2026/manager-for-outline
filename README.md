# Manager for Outline

An iOS app to manage [Outline](https://getoutline.org/) VPN servers from your
phone. It reimplements the useful half of the official **Outline Manager**
desktop app: connect to an already-deployed Outline (Shadowbox) server with its
management key, then create and manage access keys, set data limits, and watch
usage.

> Unofficial, third-party. Not affiliated with Jigsaw or Google. "Outline" is a
> trademark of its owner; this app only talks to the open-source management API.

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

This is an independent, unofficial app and is **not affiliated with, endorsed by,
or sponsored by Jigsaw or Google**. It is built as a tribute to the open-source
[Outline](https://github.com/Jigsaw-Code/outline-server) project and speaks to its
Apache-2.0 management API. "Outline" and related marks belong to their respective
owners; this project claims no rights to them and uses the name only to describe
what it is compatible with.
