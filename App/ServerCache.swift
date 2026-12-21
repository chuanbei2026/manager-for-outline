import Foundation
import OutlineManagerCore

/// A cached snapshot of one server's live state, with the time it was fetched.
struct ServerSnapshot: Codable, Equatable {
    var info: OutlineServerInfo?
    var keys: [AccessKey]
    var transfer: [String: Int64]
    var updatedAt: Date

    var totalUsed: Int64 { keys.reduce(0) { $0 + (transfer[$1.id] ?? 0) } }
}

/// Holds the last-fetched snapshot for every server so screens render instantly
/// from cache and only hit the network on an explicit refresh (or the first time
/// a server has no snapshot yet). Persisted to disk so the app reopens on the
/// last known state instead of a spinner.
@MainActor
final class ServerCache: ObservableObject {
    @Published private(set) var snapshots: [String: ServerSnapshot] = [:]

    private let fileURL: URL

    init() {
        let dir = (try? FileManager.default.url(for: .applicationSupportDirectory,
                                                in: .userDomainMask,
                                                appropriateFor: nil,
                                                create: true))
            ?? FileManager.default.temporaryDirectory
        self.fileURL = dir.appendingPathComponent("server-cache.json")
        load()
    }

    func snapshot(for id: UUID) -> ServerSnapshot? { snapshots[id.uuidString] }

    func store(_ snapshot: ServerSnapshot, for id: UUID) {
        snapshots[id.uuidString] = snapshot
        persist()
    }

    func remove(_ id: UUID) {
        snapshots.removeValue(forKey: id.uuidString)
        persist()
    }

    /// Drop cache entries for servers that no longer exist.
    func prune(keeping ids: [UUID]) {
        let keep = Set(ids.map(\.uuidString))
        let before = snapshots.count
        snapshots = snapshots.filter { keep.contains($0.key) }
        if snapshots.count != before { persist() }
    }

    private func load() {
        guard let data = try? Data(contentsOf: fileURL),
              let decoded = try? Self.decoder.decode([String: ServerSnapshot].self, from: data)
        else { return }
        snapshots = decoded
    }

    private func persist() {
        guard let data = try? Self.encoder.encode(snapshots) else { return }
        try? data.write(to: fileURL, options: .atomic)
    }

    private static let encoder: JSONEncoder = {
        let e = JSONEncoder()
        e.dateEncodingStrategy = .iso8601
        return e
    }()

    private static let decoder: JSONDecoder = {
        let d = JSONDecoder()
        d.dateDecodingStrategy = .iso8601
        return d
    }()
}

/// Fetch one server's live state over the network and write it into the cache.
/// Returns an error message on failure, or nil on success. Centralizes the fetch
/// so ServerDetailView and the Dashboard refresh the same way.
@MainActor
func refreshSnapshot(serverID: UUID, model: AppModel, cache: ServerCache) async -> String? {
    guard let server = model.servers.first(where: { $0.id == serverID }) else {
        return "Server not found"
    }
    do {
        let client = try model.client(for: server)
        async let infoTask = client.getServerInfo()
        async let keysTask = client.listAccessKeys()
        let info = try await infoTask
        let fetchedKeys = try await keysTask
        let keys = fetchedKeys.sorted { lhs, rhs in
            (Int(lhs.id) ?? 0, lhs.id) < (Int(rhs.id) ?? 0, rhs.id)
        }
        var transfer: [String: Int64] = [:]
        if let metrics = try? await client.getTransferMetrics() {
            transfer = metrics.bytesTransferredByUserId
        }
        cache.store(ServerSnapshot(info: info, keys: keys, transfer: transfer, updatedAt: Date()),
                    for: serverID)
        // Keep the stored display name in step with the live server name.
        if let name = info.name, !name.isEmpty, name != server.displayName {
            var updated = server
            updated.displayName = name
            model.update(updated)
        }
        return nil
    } catch let error as OutlineAPIError {
        return error.message
    } catch {
        return error.localizedDescription
    }
}
