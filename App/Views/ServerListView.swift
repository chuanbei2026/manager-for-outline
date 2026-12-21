import SwiftUI
import OutlineManagerCore

/// The root screen: every server the user has added, with an entry point to add
/// another. Mirrors Outline Manager's server picker.
struct ServerListView: View {
    @EnvironmentObject private var model: AppModel
    @State private var showingAdd = false

    var body: some View {
        NavigationStack {
            Group {
                if model.servers.isEmpty {
                    emptyState
                } else {
                    serverList
                }
            }
            .navigationTitle("Servers")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        showingAdd = true
                    } label: {
                        Label("Add server", systemImage: "plus")
                    }
                }
            }
            .sheet(isPresented: $showingAdd) {
                AddServerView()
            }
        }
    }

    private var serverList: some View {
        List {
            ForEach(model.servers) { server in
                NavigationLink(value: server.id) {
                    HStack(spacing: 12) {
                        RobotAvatarView(style: RobotAvatarStyle.resolve(for: server), size: 42)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(server.displayName)
                                .font(.headline)
                            Text(server.host)
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }
            .onDelete { model.remove(atOffsets: $0) }
        }
        .navigationDestination(for: UUID.self) { id in
            if let server = model.servers.first(where: { $0.id == id }) {
                ServerDetailView(serverID: server.id)
            }
        }
    }

    private var emptyState: some View {
        ContentUnavailableView {
            Label("No servers", systemImage: "externaldrive.badge.wifi")
        } description: {
            Text("Add an Outline server with its management key to manage access keys, data limits and usage.")
        } actions: {
            Button("Add server") { showingAdd = true }
                .buttonStyle(.borderedProminent)
            Button("Try a demo server") { model.addDemoServer() }
                .font(.footnote)
        }
    }
}

/// Add a server by pasting its management config (the `{"apiUrl":…,"certSha256":…}`
/// line Outline prints), then verifying the connection before saving.
struct AddServerView: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.dismiss) private var dismiss

    @State private var text = ""
    @State private var busy = false
    @State private var errorMessage: String?

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextEditor(text: $text)
                        .frame(minHeight: 120)
                        .font(.system(.footnote, design: .monospaced))
                        .autocorrectionDisabled()
                        .textInputAutocapitalization(.never)
                    Button {
                        if let s = UIPasteboard.general.string { text = s }
                    } label: {
                        Label("Paste from clipboard", systemImage: "doc.on.clipboard")
                    }
                } header: {
                    Text("Management key")
                } footer: {
                    Text("Paste the line that looks like {\"apiUrl\":\"https://…\",\"certSha256\":\"…\"}. In Outline Manager it is under Settings; on a server installed with the script it is in /opt/outline/access.txt.")
                }

                if let errorMessage {
                    Section {
                        Text(errorMessage)
                            .foregroundStyle(.red)
                            .font(.footnote)
                    }
                }

                Section {
                    Button {
                        model.addDemoServer()
                        dismiss()
                    } label: {
                        Label("Load demo server", systemImage: "wand.and.stars")
                    }
                } footer: {
                    Text("Explore the app with a built-in demo server and sample data — no real server needed. Nothing leaves your device.")
                }
            }
            .navigationTitle("Add server")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    if busy {
                        ProgressView()
                    } else {
                        Button("Connect") { Task { await connect() } }
                            .disabled(text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }
                }
            }
        }
    }

    private func connect() async {
        errorMessage = nil
        guard let config = ManagementConfig.parse(fromPastedText: text) else {
            errorMessage = "That doesn't look like a management key. Make sure you copied the whole line including the curly brackets."
            return
        }
        busy = true
        defer { busy = false }
        do {
            let client = try OutlineAPIClient(config: config)
            let info = try await client.getServerInfo()
            let name = info.name?.trimmingCharacters(in: .whitespaces)
            let display = (name?.isEmpty == false ? name! : nil) ?? config.host ?? "Outline server"
            model.add(StoredServer(displayName: display, config: config))
            dismiss()
        } catch let error as OutlineAPIError {
            errorMessage = error.message
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
