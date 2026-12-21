import SwiftUI
import OutlineManagerCore

/// Aggregate stats across every server, read instantly from the cache. A manual
/// "Refresh all" (or pull-to-refresh) updates each server over the network.
struct DashboardView: View {
    @EnvironmentObject private var model: AppModel
    @EnvironmentObject private var cache: ServerCache
    @Environment(\.scenePhase) private var scenePhase
    @State private var refreshing = false

    /// How often the dashboard quietly refreshes while it's visible and in the
    /// foreground.
    private let autoRefreshInterval: Duration = .seconds(30)

    var body: some View {
        NavigationStack {
            Group {
                if model.servers.isEmpty {
                    ContentUnavailableView {
                        Label("No servers yet", systemImage: "chart.bar")
                    } description: {
                        Text("Add a server to see keys and usage across all of them here.")
                    }
                } else {
                    List {
                        totalsSection
                        serversSection
                    }
                }
            }
            .navigationTitle("Dashboard")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    if refreshing {
                        ProgressView()
                    } else if !model.servers.isEmpty {
                        Button {
                            Task { await refreshAll() }
                        } label: {
                            Label("Refresh all", systemImage: "arrow.clockwise")
                        }
                    }
                }
            }
            .refreshable { await refreshAll(silent: true) }
            .onAppear { cache.prune(keeping: model.servers.map(\.id)) }
            .task(id: scenePhase) { await autoRefresh() }
        }
    }

    /// Refresh every server on appear and when the app returns to the foreground,
    /// then quietly every `autoRefreshInterval` while visible. Bound to
    /// `scenePhase` via `.task(id:)`, so it's cancelled on disappear or when the
    /// app backgrounds — no background polling, no manual timer to tear down.
    private func autoRefresh() async {
        guard scenePhase == .active, !model.servers.isEmpty else { return }
        await refreshAll()
        while !Task.isCancelled {
            try? await Task.sleep(for: autoRefreshInterval)
            if Task.isCancelled { break }
            await refreshAll(silent: true)
        }
    }

    private var entries: [(server: StoredServer, snap: ServerSnapshot?)] {
        model.servers.map { ($0, cache.snapshot(for: $0.id)) }
    }

    private var totalKeys: Int { entries.reduce(0) { $0 + ($1.snap?.keys.count ?? 0) } }
    private var totalUsed: Int64 { entries.reduce(0) { $0 + ($1.snap?.totalUsed ?? 0) } }
    private var oldestUpdate: Date? { entries.compactMap { $0.snap?.updatedAt }.min() }

    private var totalsSection: some View {
        Section {
            HStack {
                stat("\(model.servers.count)", "Servers")
                Divider()
                stat("\(totalKeys)", "Access keys")
                Divider()
                stat(ByteFormat.string(totalUsed), "Data used")
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 4)
        } footer: {
            if let oldestUpdate {
                Text("As of \(oldestUpdate.formatted(.relative(presentation: .named))) · pull to refresh")
            } else {
                Text("Pull down or tap refresh to load live usage.")
            }
        }
    }

    private var serversSection: some View {
        Section("Servers") {
            ForEach(entries, id: \.server.id) { entry in
                HStack(spacing: 12) {
                    RobotAvatarView(style: RobotAvatarStyle.resolve(for: entry.server), size: 38)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(entry.server.displayName).font(.headline)
                        if let snap = entry.snap {
                            Text("^[\(snap.keys.count) key](inflect: true) · \(ByteFormat.string(snap.totalUsed)) used")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                            Text("Updated \(snap.updatedAt.formatted(.relative(presentation: .named)))")
                                .font(.caption)
                                .foregroundStyle(.tertiary)
                        } else {
                            Text("Not loaded yet")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                    }
                    Spacer(minLength: 0)
                }
                .padding(.vertical, 2)
            }
        }
    }

    private func stat(_ value: String, _ label: String) -> some View {
        VStack(spacing: 2) {
            Text(value).font(.title3).bold().monospacedDigit()
            Text(label).font(.caption).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
    }

    /// Refresh every server's snapshot. `silent` skips the toolbar spinner, for
    /// background auto-refreshes; the cached totals stay on screen while it runs.
    private func refreshAll(silent: Bool = false) async {
        if !silent { refreshing = true }
        defer { if !silent { refreshing = false } }
        for server in model.servers {
            _ = await refreshSnapshot(serverID: server.id, model: model, cache: cache)
        }
    }
}
