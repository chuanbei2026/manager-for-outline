import Foundation

/// The management operations one Outline server exposes.
///
/// Both ``OutlineAPIClient`` (real network + cert pinning) and
/// ``MockOutlineClient`` (in-memory demo data) conform to this, so the UI can be
/// driven either against a live server or against a canned demo server without
/// any networking. Every method maps to one Shadowbox management API endpoint.
public protocol OutlineManaging: Sendable {
    // Server
    func getServerInfo() async throws -> OutlineServerInfo
    func renameServer(name: String) async throws
    func setHostnameForAccessKeys(_ hostname: String) async throws
    func setPortForNewAccessKeys(_ port: Int) async throws

    // Access keys
    func listAccessKeys() async throws -> [AccessKey]
    func createAccessKey(name: String?) async throws -> AccessKey
    func renameAccessKey(id: String, name: String) async throws
    func deleteAccessKey(id: String) async throws

    // Data limits
    func setDataLimit(keyId id: String, bytes: Int64) async throws
    func removeDataLimit(keyId id: String) async throws
    func setDefaultDataLimit(bytes: Int64) async throws
    func removeDefaultDataLimit() async throws

    // Metrics
    func getTransferMetrics() async throws -> TransferMetrics
    func getMetricsEnabled() async throws -> Bool
    func setMetricsEnabled(_ enabled: Bool) async throws
}
