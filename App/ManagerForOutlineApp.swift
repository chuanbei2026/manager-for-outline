import SwiftUI
import OutlineManagerCore

@main
struct ManagerForOutlineApp: App {
    @StateObject private var model = AppModel()
    @StateObject private var cache = ServerCache()

    var body: some Scene {
        WindowGroup {
            RootTabView()
                .environmentObject(model)
                .environmentObject(cache)
        }
    }
}

/// App-wide state: the list of added servers and their persistence.
@MainActor
final class AppModel: ObservableObject {
    @Published private(set) var servers: [StoredServer] = []
    private let store: KeychainServerStore
    /// Shared demo clients, keyed by server id, so in-memory demo edits persist
    /// across screen reloads for the lifetime of the app.
    private var demoClients: [UUID: MockOutlineClient] = [:]

    init(store: KeychainServerStore = KeychainServerStore()) {
        self.store = store
        self.servers = store.load()
    }

    func add(_ server: StoredServer) {
        servers.append(server)
        persist()
    }

    func update(_ server: StoredServer) {
        guard let index = servers.firstIndex(where: { $0.id == server.id }) else { return }
        servers[index] = server
        persist()
    }

    func remove(_ server: StoredServer) {
        servers.removeAll { $0.id == server.id }
        persist()
    }

    func remove(atOffsets offsets: IndexSet) {
        servers.remove(atOffsets: offsets)
        persist()
    }

    /// A management client for a server: a real network client, or the shared
    /// in-memory demo client for the built-in demo server. Throws if a real
    /// stored URL is invalid.
    func client(for server: StoredServer) throws -> any OutlineManaging {
        if server.isDemo {
            if let existing = demoClients[server.id] { return existing }
            let client = MockOutlineClient()
            demoClients[server.id] = client
            return client
        }
        return try OutlineAPIClient(config: server.config)
    }

    /// Add the built-in demo server if it isn't already present.
    func addDemoServer() {
        guard !servers.contains(where: { $0.id == StoredServer.demoID }) else { return }
        add(StoredServer.demo())
    }

    private func persist() {
        store.save(servers)
    }
}
