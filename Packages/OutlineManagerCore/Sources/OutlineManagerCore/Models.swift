import Foundation

/// A byte quota used by Outline for per-key and server-wide data limits.
/// Mirrors the Shadowbox API `DataLimit` schema: `{ "bytes": <int> }`.
public struct DataLimit: Codable, Sendable, Equatable, Hashable {
    public var bytes: Int64

    public init(bytes: Int64) {
        self.bytes = bytes
    }
}

/// Server metadata returned by `GET /server`.
///
/// The documented schema has `name`, `serverId`, `metricsEnabled`,
/// `createdTimestampMs` and `portForNewAccessKeys`; real servers also return
/// `version`, `hostnameForAccessKeys` and `accessKeyDataLimit`, so all of these
/// are optional to stay compatible across Shadowbox versions.
public struct OutlineServerInfo: Codable, Sendable, Equatable {
    public var name: String?
    public var serverId: String?
    public var metricsEnabled: Bool?
    public var createdTimestampMs: Double?
    public var portForNewAccessKeys: Int?
    public var version: String?
    public var hostnameForAccessKeys: String?
    public var accessKeyDataLimit: DataLimit?

    public init(
        name: String? = nil,
        serverId: String? = nil,
        metricsEnabled: Bool? = nil,
        createdTimestampMs: Double? = nil,
        portForNewAccessKeys: Int? = nil,
        version: String? = nil,
        hostnameForAccessKeys: String? = nil,
        accessKeyDataLimit: DataLimit? = nil
    ) {
        self.name = name
        self.serverId = serverId
        self.metricsEnabled = metricsEnabled
        self.createdTimestampMs = createdTimestampMs
        self.portForNewAccessKeys = portForNewAccessKeys
        self.version = version
        self.hostnameForAccessKeys = hostnameForAccessKeys
        self.accessKeyDataLimit = accessKeyDataLimit
    }
}

/// An access key (a user) on an Outline server. Mirrors the API `AccessKey`
/// schema returned by `GET /access-keys`, `POST /access-keys`, etc.
///
/// `id` is a short numeric string ("1", "2", ...). `accessUrl` is the full
/// `ss://` link a client imports to connect.
public struct AccessKey: Codable, Sendable, Identifiable, Equatable {
    public var id: String
    public var name: String?
    public var password: String?
    public var port: Int?
    public var method: String?
    public var accessUrl: String?
    public var dataLimit: DataLimit?

    public init(
        id: String,
        name: String? = nil,
        password: String? = nil,
        port: Int? = nil,
        method: String? = nil,
        accessUrl: String? = nil,
        dataLimit: DataLimit? = nil
    ) {
        self.id = id
        self.name = name
        self.password = password
        self.port = port
        self.method = method
        self.accessUrl = accessUrl
        self.dataLimit = dataLimit
    }

    /// A display label that falls back to "Key <id>" when the key is unnamed,
    /// matching how Outline Manager shows unnamed keys.
    public var displayName: String {
        if let name, !name.trimmingCharacters(in: .whitespaces).isEmpty {
            return name
        }
        return "Key \(id)"
    }
}

/// Response of `GET /access-keys`.
struct AccessKeyList: Codable {
    var accessKeys: [AccessKey]
}

/// Response of `GET /metrics/transfer`:
/// `{ "bytesTransferredByUserId": { "1": 1008040941, ... } }`.
public struct TransferMetrics: Codable, Sendable, Equatable {
    public var bytesTransferredByUserId: [String: Int64]

    public init(bytesTransferredByUserId: [String: Int64] = [:]) {
        self.bytesTransferredByUserId = bytesTransferredByUserId
    }
}

/// Response of `GET /metrics/enabled`.
struct MetricsEnabledResponse: Codable {
    var metricsEnabled: Bool
}

/// Error body shape used by the Shadowbox API, e.g.
/// `{ "code": "NotFoundError", "message": "No access key found" }`.
struct APIErrorBody: Codable {
    var code: String?
    var message: String?
}
