import Foundation

/// An in-memory ``OutlineManaging`` with canned data, for driving the UI without
/// a real server (a "demo server").
///
/// It holds mutable server state and reflects every management call, so the full
/// UI flow — add / rename / delete keys, set limits, rename the server, toggle
/// metrics — works end to end against believable data. It performs no
/// networking and reads no credentials. One instance should be shared for a
/// given demo server so edits persist across screen reloads.
public actor MockOutlineClient: OutlineManaging {
    private var info: OutlineServerInfo
    private var keys: [AccessKey]
    private var transfer: [String: Int64]
    private var metricsEnabled: Bool
    private var nextId: Int

    private static let gb: Int64 = 1024 * 1024 * 1024

    public init() {
        self.info = OutlineServerInfo(
            name: "Demo Outline Server",
            serverId: "demo-0000-0000-0000",
            metricsEnabled: false,
            createdTimestampMs: Date(timeIntervalSinceNow: -86_400 * 37).timeIntervalSince1970 * 1000,
            portForNewAccessKeys: 443,
            version: "1.12.3",
            hostnameForAccessKeys: "demo.example.com",
            accessKeyDataLimit: nil
        )
        func key(_ id: Int, _ name: String?, limitGB: Int64? = nil) -> AccessKey {
            AccessKey(
                id: String(id),
                name: name,
                password: "demo-secret-\(id)",
                port: 443,
                method: "chacha20-ietf-poly1305",
                accessUrl: Self.demoAccessUrl(id: id, name: name),
                dataLimit: limitGB.map { DataLimit(bytes: $0 * Self.gb) }
            )
        }
        self.keys = [
            key(1, "Alice"),
            key(2, "Bob", limitGB: 10),
            key(3, "Café Wi-Fi", limitGB: 50),
            key(4, nil),
        ]
        self.transfer = [
            "1": Int64(12.4 * Double(Self.gb)),
            "2": Int64(3.1 * Double(Self.gb)),
            "3": Int64(47.6 * Double(Self.gb)),
            "4": Int64(0.2 * Double(Self.gb)),
        ]
        self.metricsEnabled = false
        self.nextId = 5
    }

    private static func demoAccessUrl(id: Int, name: String?) -> String {
        // A syntactically valid ss:// URL (userinfo is base64 of method:password),
        // purely for demo display / QR. Not a real credential.
        let userInfo = Data("chacha20-ietf-poly1305:demo-secret-\(id)".utf8).base64EncodedString()
        let tag = (name.flatMap { $0.addingPercentEncoding(withAllowedCharacters: .urlFragmentAllowed) }) ?? "Key%20\(id)"
        return "ss://\(userInfo)@demo.example.com:443/?outline=1#\(tag)"
    }

    // MARK: - Server

    public func getServerInfo() throws -> OutlineServerInfo { info }

    public func renameServer(name: String) throws {
        info.name = name
    }

    public func setHostnameForAccessKeys(_ hostname: String) throws {
        info.hostnameForAccessKeys = hostname
    }

    public func setPortForNewAccessKeys(_ port: Int) throws {
        info.portForNewAccessKeys = port
    }

    // MARK: - Access keys

    public func listAccessKeys() throws -> [AccessKey] { keys }

    public func createAccessKey(name: String?) throws -> AccessKey {
        let id = nextId
        nextId += 1
        let trimmed = name?.trimmingCharacters(in: .whitespaces)
        let finalName = (trimmed?.isEmpty == false) ? trimmed : nil
        let key = AccessKey(
            id: String(id),
            name: finalName,
            password: "demo-secret-\(id)",
            port: info.portForNewAccessKeys ?? 443,
            method: "chacha20-ietf-poly1305",
            accessUrl: Self.demoAccessUrl(id: id, name: finalName),
            dataLimit: nil
        )
        keys.append(key)
        transfer[key.id] = 0
        return key
    }

    public func renameAccessKey(id: String, name: String) throws {
        guard let idx = keys.firstIndex(where: { $0.id == id }) else { return }
        keys[idx].name = name.trimmingCharacters(in: .whitespaces)
        keys[idx].accessUrl = Self.demoAccessUrl(id: Int(id) ?? 0, name: keys[idx].name)
    }

    public func deleteAccessKey(id: String) throws {
        keys.removeAll { $0.id == id }
        transfer[id] = nil
    }

    // MARK: - Data limits

    public func setDataLimit(keyId id: String, bytes: Int64) throws {
        guard let idx = keys.firstIndex(where: { $0.id == id }) else { return }
        keys[idx].dataLimit = DataLimit(bytes: bytes)
    }

    public func removeDataLimit(keyId id: String) throws {
        guard let idx = keys.firstIndex(where: { $0.id == id }) else { return }
        keys[idx].dataLimit = nil
    }

    public func setDefaultDataLimit(bytes: Int64) throws {
        info.accessKeyDataLimit = DataLimit(bytes: bytes)
    }

    public func removeDefaultDataLimit() throws {
        info.accessKeyDataLimit = nil
    }

    // MARK: - Metrics

    public func getTransferMetrics() throws -> TransferMetrics {
        TransferMetrics(bytesTransferredByUserId: transfer)
    }

    public func getMetricsEnabled() throws -> Bool { metricsEnabled }

    public func setMetricsEnabled(_ enabled: Bool) throws {
        metricsEnabled = enabled
        info.metricsEnabled = enabled
    }
}
