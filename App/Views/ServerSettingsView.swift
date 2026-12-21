import SwiftUI
import OutlineManagerCore

/// Server-wide settings: name, hostname and port for new keys, the default data
/// limit, anonymous metrics sharing, server info, and removing the server from
/// this app.
struct ServerSettingsView: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.dismiss) private var dismiss

    let serverID: UUID
    let initialInfo: OutlineServerInfo?
    let onChange: () async -> Void

    @State private var info: OutlineServerInfo?
    @State private var name = ""
    @State private var hostname = ""
    @State private var port = ""
    @State private var metricsEnabled = false
    @State private var hasDefaultLimit = false
    @State private var limitValue = ""
    @State private var limitUnit: ByteFormat.Unit = .gb
    @State private var busy = false
    @State private var errorMessage: String?
    @State private var confirmingRemove = false

    init(serverID: UUID, info: OutlineServerInfo?, onChange: @escaping () async -> Void) {
        self.serverID = serverID
        self.initialInfo = info
        self.onChange = onChange
    }

    private var server: StoredServer? { model.servers.first { $0.id == serverID } }
    private var client: (any OutlineManaging)? {
        guard let server else { return nil }
        return try? model.client(for: server)
    }

    var body: some View {
        Form {
            if let errorMessage {
                Section { Text(errorMessage).foregroundStyle(.red).font(.footnote) }
            }

            Section("Server name") {
                TextField("Name", text: $name)
                Button("Save name") { Task { await renameServer() } }
                    .disabled(busy || name.trimmingCharacters(in: .whitespaces).isEmpty || name == (info?.name ?? ""))
            }

            Section {
                avatarPicker
            } header: {
                Text("Avatar")
            } footer: {
                Text("Pick a face to tell this server apart at a glance. Shown only in this app.")
            }

            Section {
                TextField("Hostname or IP for access keys", text: $hostname)
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.never)
                Button("Save hostname") { Task { await saveHostname() } }
                    .disabled(busy || hostname.trimmingCharacters(in: .whitespaces).isEmpty)
            } header: {
                Text("Hostname")
            } footer: {
                Text("The address new access keys point clients to. Changing it only affects keys created afterwards.")
            }

            Section {
                TextField("Port for new access keys", text: $port)
                    .keyboardType(.numberPad)
                Button("Save port") { Task { await savePort() } }
                    .disabled(busy || Int(port) == nil)
            } header: {
                Text("Port for new keys")
            } footer: {
                Text("Keys created from now on will use this port.")
            }

            Section {
                Toggle("Default data limit", isOn: $hasDefaultLimit)
                if hasDefaultLimit {
                    HStack {
                        TextField("Amount", text: $limitValue)
                            .keyboardType(.decimalPad)
                        Picker("Unit", selection: $limitUnit) {
                            ForEach(ByteFormat.Unit.allCases, id: \.self) { Text($0.label).tag($0) }
                        }
                        .labelsHidden().pickerStyle(.menu)
                    }
                    Button("Save default limit") { Task { await saveDefaultLimit() } }
                        .disabled(busy || ByteFormat.parse(limitValue, defaultUnit: limitUnit) == nil)
                } else if info?.accessKeyDataLimit != nil {
                    Button("Remove default limit") { Task { await removeDefaultLimit() } }
                        .disabled(busy)
                }
            } header: {
                Text("Default data limit")
            } footer: {
                Text("Applies to every key that doesn't have its own limit.")
            }

            Section {
                Toggle("Share anonymous metrics", isOn: $metricsEnabled)
                    .onChange(of: metricsEnabled) { _, newValue in
                        Task { await setMetrics(newValue) }
                    }
            } footer: {
                Text("Sends anonymous usage metrics to the server operator's Outline metrics, as in Outline Manager.")
            }

            Section("Info") {
                if let id = info?.serverId { LabeledContent("Server ID", value: id).font(.footnote) }
                if let version = info?.version { LabeledContent("Version", value: version) }
                if let created = info?.createdTimestampMs {
                    LabeledContent("Created", value: Date(timeIntervalSince1970: created / 1000)
                        .formatted(date: .abbreviated, time: .omitted))
                }
                if let server { LabeledContent("API host", value: server.host).font(.footnote) }
            }

            Section {
                Button(role: .destructive) { confirmingRemove = true } label: {
                    Label("Remove server from app", systemImage: "trash")
                }
            } footer: {
                Text("Removes it from this app only. The server keeps running and all keys stay valid.")
            }
        }
        .navigationTitle("Settings")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
        .confirmationDialog("Remove this server?", isPresented: $confirmingRemove, titleVisibility: .visible) {
            Button("Remove", role: .destructive) {
                if let server { model.remove(server) }
                dismiss()
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("It will be removed from this app. Nothing on the server changes.")
        }
    }

    private var avatarPicker: some View {
        let current = server.map { RobotAvatarStyle.resolve(for: $0).id }
        return LazyVGrid(columns: [GridItem(.adaptive(minimum: 54), spacing: 12)], spacing: 12) {
            ForEach(RobotAvatarStyle.catalog) { style in
                Button {
                    if var s = server { s.avatar = style.id; model.update(s) }
                } label: {
                    RobotAvatarView(style: style, size: 52)
                        .overlay {
                            RoundedRectangle(cornerRadius: 52 * 0.24, style: .continuous)
                                .strokeBorder(style.id == current ? Color.accentColor : .clear, lineWidth: 3)
                        }
                        .overlay(alignment: .bottomTrailing) {
                            if style.id == current {
                                Image(systemName: "checkmark.circle.fill")
                                    .font(.system(size: 17))
                                    .foregroundStyle(.white, Color.accentColor)
                                    .offset(x: 4, y: 4)
                            }
                        }
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.vertical, 4)
    }

    // MARK: - Load

    private func load() async {
        applyInfo(initialInfo)
        guard let client else { return }
        if let fresh = try? await client.getServerInfo() {
            info = fresh
            applyInfo(fresh)
        }
        if let enabled = try? await client.getMetricsEnabled() {
            metricsEnabled = enabled
        }
    }

    private func applyInfo(_ info: OutlineServerInfo?) {
        guard let info else { return }
        self.info = self.info ?? info
        name = info.name ?? name
        hostname = info.hostnameForAccessKeys ?? hostname
        if let p = info.portForNewAccessKeys { port = String(p) }
        if let bytes = info.accessKeyDataLimit?.bytes {
            hasDefaultLimit = true
            if limitValue.isEmpty {
                limitValue = String(format: "%g", Double(bytes) / (1024 * 1024 * 1024))
            }
        }
    }

    // MARK: - Actions

    private func renameServer() async {
        await run {
            let trimmed = name.trimmingCharacters(in: .whitespaces)
            try await client?.renameServer(name: trimmed)
            if var server { server.displayName = trimmed; model.update(server) }
        }
    }

    private func saveHostname() async {
        await run { try await client?.setHostnameForAccessKeys(hostname.trimmingCharacters(in: .whitespaces)) }
    }

    private func savePort() async {
        guard let p = Int(port) else { return }
        await run { try await client?.setPortForNewAccessKeys(p) }
    }

    private func saveDefaultLimit() async {
        guard let bytes = ByteFormat.parse(limitValue, defaultUnit: limitUnit) else { return }
        await run { try await client?.setDefaultDataLimit(bytes: bytes) }
    }

    private func removeDefaultLimit() async {
        await run { try await client?.removeDefaultDataLimit() }
    }

    private func setMetrics(_ enabled: Bool) async {
        await run { try await client?.setMetricsEnabled(enabled) }
    }

    private func run(_ work: @escaping () async throws -> Void) async {
        busy = true
        defer { busy = false }
        do {
            try await work()
            errorMessage = nil
            await onChange()
        } catch let error as OutlineAPIError {
            errorMessage = error.message
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
