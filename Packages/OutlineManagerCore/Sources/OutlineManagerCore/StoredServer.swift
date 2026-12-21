import Foundation

/// A server the user has added, as persisted locally.
///
/// `config` contains the full management credentials (`apiUrl` includes a secret
/// path, and `certSha256` pins the certificate). This is equivalent to root
/// control of the VPN server, so it is stored in the Keychain, never in plain
/// `UserDefaults` — see ``KeychainServerStore``.
public struct StoredServer: Codable, Sendable, Identifiable, Equatable {
    public var id: UUID
    /// A user-facing label; defaults to the server's own name or its host.
    public var displayName: String
    public var config: ManagementConfig
    /// The id of the robot avatar the user picked for this server. `nil` means no
    /// explicit choice, so the UI shows a stable avatar derived from `id`. Kept as
    /// a plain string so the model layer carries no UI dependency.
    public var avatar: String?

    public init(id: UUID = UUID(), displayName: String, config: ManagementConfig, avatar: String? = nil) {
        self.id = id
        self.displayName = displayName
        self.config = config
        self.avatar = avatar
    }

    public var host: String { config.host ?? displayName }

    /// Whether this is the built-in demo server (backed by ``MockOutlineClient``).
    public var isDemo: Bool { config.isDemo }

    /// A fixed id for the demo server, so its demo client can be cached and its
    /// navigation stays stable across launches.
    public static let demoID = UUID(uuidString: "DE110000-0000-4000-A000-000000000001")!

    /// The built-in demo server entry.
    public static func demo() -> StoredServer {
        StoredServer(id: demoID, displayName: "Demo Outline Server", config: .demo)
    }
}
