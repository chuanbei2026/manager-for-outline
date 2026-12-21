import SwiftUI

/// A plain-language walkthrough: how to add a server here, and how to connect a
/// device with the Outline client app once you've made an access key.
struct InstructionsView: View {
    @EnvironmentObject private var model: AppModel
    private let outlineClientURL = URL(string: "https://getoutline.org/get-started/")!

    var body: some View {
        NavigationStack {
            List {
                Section {
                    stepRow(1, "Get your server's management key",
                            "In Outline Manager (desktop) open your server → Settings; it shows a line like {\"apiUrl\":\"https://…\",\"certSha256\":\"…\"}. On a server set up with the install script it's in /opt/outline/access.txt.")
                    stepRow(2, "Add the server here",
                            "Go to the Servers tab → + → paste the management key → Connect. The key is stored in the iOS Keychain and only ever talks to your own server.")
                } header: {
                    Text("1 · Add a server")
                }

                Section {
                    stepRow(3, "Create an access key",
                            "Open the server → Add access key. Each access key is one person or device.")
                    stepRow(4, "Set a data limit (optional)",
                            "Give one key — or the whole server — a data limit so no one uses more than you want.")
                } header: {
                    Text("2 · Manage access")
                }

                Section {
                    stepRow(5, "Install the Outline client app",
                            "On the phone or computer that will connect, install the free Outline app.")
                    Link(destination: outlineClientURL) {
                        Label("Get the Outline client app", systemImage: "arrow.down.app")
                    }
                    stepRow(6, "Share the access key",
                            "In this app open an access key → Copy its ss:// link, or show its QR code.")
                    stepRow(7, "Connect in Outline",
                            "Open the Outline app → paste the ss:// key (or scan the QR) → Connect. You're on your own VPN.")
                } header: {
                    Text("3 · Connect a device")
                } footer: {
                    Text("Outline is the open-source client by Jigsaw. Manager for Outline is an unofficial app for servers running the Outline (Shadowbox) management API, not affiliated with Jigsaw or Google.")
                }

                if model.servers.isEmpty {
                    Section {
                        Button {
                            model.addDemoServer()
                        } label: {
                            Label("Try a demo server", systemImage: "wand.and.stars")
                        }
                    } footer: {
                        Text("No real server needed — explore every screen with sample data. Nothing leaves your device.")
                    }
                }
            }
            .navigationTitle("Instructions")
        }
    }

    private func stepRow(_ number: Int, _ title: String, _ detail: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Text("\(number)")
                .font(.headline)
                .foregroundStyle(.white)
                .frame(width: 28, height: 28)
                .background(Circle().fill(Color.accentColor))
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(.headline)
                Text(detail).font(.subheadline).foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 4)
    }
}
