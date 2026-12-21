# UI flow verification — demo (mock) server

All management flows were exercised end to end in the iOS Simulator
(iPhone 17 Pro Max, iOS 27) against the built-in **demo server**, which is backed
by `MockOutlineClient` (in-memory canned data, no networking, no credentials).
This is the same UI and the same `OutlineManaging` call sites the real
`OutlineAPIClient` uses — only the implementation behind the protocol differs —
so driving it proves the screens and their management calls work.

To reproduce: launch the app → empty state → **Try a demo server** (or the
**Add server** sheet → **Load demo server**).

| # | Screenshot | Flow verified |
|---|---|---|
| 01 | `screenshots/01-empty-demo-entry.png` | Empty state + "Try a demo server" entry point |
| 02 | `screenshots/02-server-list.png` | Server list populated (server name shown) |
| 03 | `screenshots/03-server-detail-usage.png` | Server info (host/version) + access keys with usage bars + per-key limits + totals |
| 04 | `screenshots/04-add-access-key.png` | Add access key (name prompt) |
| 05 | `screenshots/05-key-detail-ss-qr.png` | Access-key detail: `ss://` link, Copy / Share, QR code |
| 06 | `screenshots/06-set-key-limit.png` | Set a per-key data limit (amount + unit) |
| 07 | `screenshots/07-limit-applied.png` | Limit reflected back on the key row (usage bar vs. 20 GB) |
| 08 | `screenshots/08-server-settings.png` | Server settings: name, hostname, port, default limit, metrics toggle, server ID |
| 09 | `screenshots/09-rename-and-metrics.png` | Rename server (→ "Home Lab Server") + metrics toggle on |
| 10 | `screenshots/10-delete-confirm.png` | Delete access key — confirmation dialog |
| 11 | `screenshots/11-after-delete.png` | Key removed (back to 4 keys) |
| 12 | `screenshots/12-key-renamed.png` | Rename access key (Key 4 → "Guest TV") |

Flows covered: add / rename / delete access key · copy & share `ss://` · QR
generation · per-key and (UI present for) server-wide data limits · show server
name + info + usage · rename server · metrics toggle.

## Real-server test (owner-authorized, in the Simulator)

Verified in the Simulator against two of the owner's own live Outline servers
(no credentials or hostnames recorded here). Result:

- Both servers **connect** from the app over real, SHA-256-pinned TLS; the app
  reads server info (Shadowbox 1.12.3), lists access keys (4 each), and shows
  per-key and total usage correctly.
- This surfaced a real bug the demo path could not: iOS **App Transport Security
  blocked the self-signed / IP-literal endpoints**, so the first connection
  failed with a certificate error even though the certificate was valid. Fixed by
  adding `NSAllowsArbitraryLoads` (see `project.yml`); trust is still enforced by
  our own SHA-256 pinning. After the fix, both servers connected.

The demo client itself does no networking; it remains the credential-free way to
exercise the UI and the App Review demo path.

Known cosmetic nit: `ByteCountFormatter` renders a zero value as "Zero KB"
(e.g. a brand-new key); the real Outline Manager shows "0 B". Tracked as polish.
