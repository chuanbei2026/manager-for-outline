import SwiftUI
import OutlineManagerCore

/// One server: its access keys with usage, plus links to per-key and server
/// settings. This is the main working screen, equivalent to Outline Manager's
/// server page. Reads from the cache first and only hits the network on an
/// explicit refresh (or the first time this server has no cached snapshot), so
/// navigating in and out doesn't re-fetch every time.
struct ServerDetailView: View {
    @EnvironmentObject private var model: AppModel
    @EnvironmentObject private var cache: ServerCache
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    let serverID: UUID

    /// How often the screen quietly refreshes while it's visible and in the
    /// foreground.
    private let autoRefreshInterval: Duration = .seconds(30)

    @State private var info: OutlineServerInfo?
    @State private var keys: [AccessKey] = []
    @State private var transfer: [String: Int64] = [:]
    @State private var updatedAt: Date?
    @State private var loading = false
    @State private var errorMessage: String?
    @State private var busyAdding = false
    @State private var showingNewKeyAlert = false
    @State private var newKeyName = ""

    private var server: StoredServer? { model.servers.first { $0.id == serverID } }

    var body: some View {
        List {
            if let errorMessage {
                Section {
                    Label(errorMessage, systemImage: "exclamationmark.triangle")
                        .foregroundStyle(.red)
                        .font(.footnote)
                }
            }

            summarySection

            Section {
                ForEach(keys) { key in
                    if let server {
                        NavigationLink {
                            AccessKeyDetailView(server: server, key: key, defaultLimit: info?.accessKeyDataLimit) {
                                await fetch()
                            }
                        } label: {
                            AccessKeyRow(key: key,
                                         usedBytes: transfer[key.id] ?? 0,
                                         effectiveLimit: key.dataLimit ?? info?.accessKeyDataLimit)
                        }
                    }
                }

                Button {
                    newKeyName = ""
                    showingNewKeyAlert = true
                } label: {
                    if busyAdding {
                        HStack { ProgressView(); Text("Adding…") }
                    } else {
                        Label("Add access key", systemImage: "plus.circle")
                    }
                }
                .disabled(busyAdding || server == nil)
            } header: {
                Text("Access keys")
            } footer: {
                if !keys.isEmpty {
                    Text("^[\(keys.count) key](inflect: true) · \(ByteFormat.string(totalUsed)) used")
                }
            }

            if let server {
                Section {
                    NavigationLink {
                        ServerSettingsView(serverID: server.id, info: info) {
                            await fetch()
                        }
                    } label: {
                        Label("Server settings", systemImage: "gearshape")
                    }
                }
            }
        }
        .navigationTitle(server?.displayName ?? "Server")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                if loading {
                    ProgressView()
                } else {
                    Button {
                        Task { await fetch() }
                    } label: {
                        Label("Refresh", systemImage: "arrow.clockwise")
                    }
                }
            }
        }
        .refreshable { await fetch(silent: true) }
        .onAppear { applyCacheIfNeeded() }
        .task(id: scenePhase) { await autoRefresh() }
        .onChange(of: model.servers.contains { $0.id == serverID }) { _, stillExists in
            if !stillExists { dismiss() }
        }
        .alert("New access key", isPresented: $showingNewKeyAlert) {
            TextField("Name (optional)", text: $newKeyName)
            Button("Cancel", role: .cancel) {}
            Button("Create") { Task { await addKey() } }
        } message: {
            Text("Create a new access key clients can use to connect.")
        }
    }

    @ViewBuilder
    private var summarySection: some View {
        Section {
            if let server {
                HStack(spacing: 14) {
                    RobotAvatarView(style: RobotAvatarStyle.resolve(for: server), size: 56)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(server.displayName)
                            .font(.title3.weight(.semibold))
                        Text(server.host)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(.vertical, 4)
            }
            if let version = info?.version {
                LabeledContent("Version", value: version)
            }
            if let limit = info?.accessKeyDataLimit {
                LabeledContent("Default data limit", value: ByteFormat.string(limit.bytes))
            }
        } header: {
            Text("Server")
        } footer: {
            if let updatedAt {
                Text("Last updated \(updatedAt.formatted(.relative(presentation: .named)))")
            }
        }
    }

    private var totalUsed: Int64 {
        keys.reduce(0) { $0 + (transfer[$1.id] ?? 0) }
    }

    /// Paint cached data instantly on appear so there's no spinner flash before
    /// the live refresh lands.
    private func applyCacheIfNeeded() {
        if keys.isEmpty, let snap = cache.snapshot(for: serverID) {
            apply(snap)
        }
    }

    /// Keep the screen fresh on its own: refresh once when it appears or the app
    /// returns to the foreground, then quietly every `autoRefreshInterval` while
    /// it stays visible and active. Bound to `scenePhase` via `.task(id:)`, so the
    /// loop is cancelled automatically when the view disappears or the app goes to
    /// the background — no polling in the background, no manual timer teardown.
    private func autoRefresh() async {
        guard scenePhase == .active else { return }
        await fetch()
        while !Task.isCancelled {
            try? await Task.sleep(for: autoRefreshInterval)
            if Task.isCancelled { break }
            await fetch(silent: true)
        }
    }

    private func apply(_ snap: ServerSnapshot) {
        info = snap.info
        keys = snap.keys
        transfer = snap.transfer
        updatedAt = snap.updatedAt
        errorMessage = nil
    }

    /// Pull live state over the network and update the cache. `silent` skips the
    /// toolbar spinner, for background auto-refreshes that shouldn't flicker the
    /// chrome; the cached content stays on screen throughout either way.
    private func fetch(silent: Bool = false) async {
        guard server != nil else { return }
        if !silent { loading = true }
        defer { if !silent { loading = false } }
        if let message = await refreshSnapshot(serverID: serverID, model: model, cache: cache) {
            errorMessage = message
        } else if let snap = cache.snapshot(for: serverID) {
            apply(snap)
        }
    }

    private func addKey() async {
        guard let server else { return }
        busyAdding = true
        defer { busyAdding = false }
        do {
            let client = try model.client(for: server)
            let name = newKeyName.trimmingCharacters(in: .whitespaces)
            _ = try await client.createAccessKey(name: name.isEmpty ? nil : name)
            await fetch()
        } catch let error as OutlineAPIError {
            errorMessage = error.message
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

/// A single access-key row: name, data used, and a usage bar when a limit applies.
struct AccessKeyRow: View {
    let key: AccessKey
    let usedBytes: Int64
    let effectiveLimit: DataLimit?

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(key.displayName)
                    .font(.body)
                Spacer()
                Text(ByteFormat.string(usedBytes))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            }
            if let limit = effectiveLimit, limit.bytes > 0 {
                ProgressView(value: min(Double(usedBytes), Double(limit.bytes)),
                             total: Double(limit.bytes))
                    .tint(usedBytes >= limit.bytes ? .red : .accentColor)
                Text("\(ByteFormat.string(usedBytes)) of \(ByteFormat.string(limit.bytes))")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 2)
    }
}
