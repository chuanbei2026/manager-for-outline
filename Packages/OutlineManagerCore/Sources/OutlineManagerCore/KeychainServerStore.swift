import Foundation
import Security

/// Persists the list of added servers in the Keychain as a single JSON blob.
///
/// The management config is sensitive (root control of the VPN server), so it is
/// kept in the Keychain rather than `UserDefaults`. The whole list is stored
/// under one generic-password item keyed by `service`/`account`.
public struct KeychainServerStore: Sendable {
    private let service: String
    private let account: String

    public init(
        service: String = "com.xiangyang.managerforoutline.servers",
        account: String = "servers"
    ) {
        self.service = service
        self.account = account
    }

    public func load() -> [StoredServer] {
        var query = baseQuery()
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne

        var item: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &item)
        guard status == errSecSuccess, let data = item as? Data else {
            return []
        }
        return (try? JSONDecoder().decode([StoredServer].self, from: data)) ?? []
    }

    public func save(_ servers: [StoredServer]) {
        let data = (try? JSONEncoder().encode(servers)) ?? Data("[]".utf8)

        let query = baseQuery()
        let attributes: [String: Any] = [
            kSecValueData as String: data,
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly,
        ]

        let status = SecItemUpdate(query as CFDictionary, attributes as CFDictionary)
        if status == errSecItemNotFound {
            var insert = query
            insert[kSecValueData as String] = data
            insert[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
            SecItemAdd(insert as CFDictionary, nil)
        }
    }

    private func baseQuery() -> [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
        ]
    }
}
