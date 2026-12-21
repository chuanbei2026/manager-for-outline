import Foundation

/// An error from the Outline management API or the transport.
public struct OutlineAPIError: Error, LocalizedError, Sendable {
    public let message: String
    public let statusCode: Int?
    public let code: String?

    public init(message: String, statusCode: Int? = nil, code: String? = nil) {
        self.message = message
        self.statusCode = statusCode
        self.code = code
    }

    public var errorDescription: String? { message }

    /// True when the failure looks like a TLS / pinning / reachability problem
    /// rather than an API-level error, so callers can show "couldn't connect".
    public var isConnectionFailure: Bool { statusCode == nil }
}

/// A client for a single Outline server's management API.
///
/// Every method maps to one endpoint of the Shadowbox management API. The
/// session pins the server certificate via ``CertPinningDelegate``, so all
/// requests target the self-signed HTTPS endpoint directly.
public final class OutlineAPIClient: OutlineManaging, @unchecked Sendable {
    private let baseURLString: String
    private let session: URLSession
    private let decoder = JSONDecoder()

    public init(config: ManagementConfig) throws {
        guard let url = URL(string: config.apiUrl), url.scheme != nil else {
            throw OutlineAPIError(message: "Invalid management API URL.")
        }
        // Strip a trailing slash so path joining is predictable.
        var s = config.apiUrl
        while s.hasSuffix("/") { s.removeLast() }
        self.baseURLString = s

        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = 15
        configuration.timeoutIntervalForResource = 30
        configuration.waitsForConnectivity = false
        self.session = URLSession(
            configuration: configuration,
            delegate: CertPinningDelegate(certSha256: config.certSha256),
            delegateQueue: nil
        )
    }

    // MARK: - Server

    /// `GET /server`
    public func getServerInfo() async throws -> OutlineServerInfo {
        try await send("GET", "server", decoding: OutlineServerInfo.self)
    }

    /// `PUT /name` — rename the server.
    public func renameServer(name: String) async throws {
        try await sendNoContent("PUT", "name", body: ["name": name])
    }

    /// `PUT /server/hostname-for-access-keys`
    public func setHostnameForAccessKeys(_ hostname: String) async throws {
        try await sendNoContent("PUT", "server/hostname-for-access-keys", body: ["hostname": hostname])
    }

    /// `PUT /server/port-for-new-access-keys`
    public func setPortForNewAccessKeys(_ port: Int) async throws {
        try await sendNoContent("PUT", "server/port-for-new-access-keys", body: ["port": port])
    }

    // MARK: - Access keys

    /// `GET /access-keys`
    public func listAccessKeys() async throws -> [AccessKey] {
        try await send("GET", "access-keys", decoding: AccessKeyList.self).accessKeys
    }

    /// `POST /access-keys` then, if a name is supplied, `PUT /access-keys/{id}/name`.
    ///
    /// Creating then renaming keeps us compatible with older servers whose
    /// `POST` ignores a body.
    @discardableResult
    public func createAccessKey(name: String? = nil) async throws -> AccessKey {
        let created = try await send("POST", "access-keys", decoding: AccessKey.self)
        if let name, !name.trimmingCharacters(in: .whitespaces).isEmpty {
            try await renameAccessKey(id: created.id, name: name)
            return AccessKey(
                id: created.id, name: name, password: created.password,
                port: created.port, method: created.method,
                accessUrl: created.accessUrl, dataLimit: created.dataLimit
            )
        }
        return created
    }

    /// `PUT /access-keys/{id}/name`
    public func renameAccessKey(id: String, name: String) async throws {
        try await sendNoContent("PUT", "access-keys/\(escape(id))/name", body: ["name": name])
    }

    /// `DELETE /access-keys/{id}`
    public func deleteAccessKey(id: String) async throws {
        try await sendNoContent("DELETE", "access-keys/\(escape(id))")
    }

    // MARK: - Data limits

    /// `PUT /access-keys/{id}/data-limit`
    public func setDataLimit(keyId id: String, bytes: Int64) async throws {
        try await sendNoContent("PUT", "access-keys/\(escape(id))/data-limit",
                                body: ["limit": ["bytes": bytes]])
    }

    /// `DELETE /access-keys/{id}/data-limit`
    public func removeDataLimit(keyId id: String) async throws {
        try await sendNoContent("DELETE", "access-keys/\(escape(id))/data-limit")
    }

    /// `PUT /server/access-key-data-limit` — default limit applied to every key.
    public func setDefaultDataLimit(bytes: Int64) async throws {
        try await sendNoContent("PUT", "server/access-key-data-limit",
                                body: ["limit": ["bytes": bytes]])
    }

    /// `DELETE /server/access-key-data-limit`
    public func removeDefaultDataLimit() async throws {
        try await sendNoContent("DELETE", "server/access-key-data-limit")
    }

    // MARK: - Metrics

    /// `GET /metrics/transfer` — bytes transferred per access-key id.
    public func getTransferMetrics() async throws -> TransferMetrics {
        try await send("GET", "metrics/transfer", decoding: TransferMetrics.self)
    }

    /// `GET /metrics/enabled` — whether anonymous metrics sharing is on.
    public func getMetricsEnabled() async throws -> Bool {
        try await send("GET", "metrics/enabled", decoding: MetricsEnabledResponse.self).metricsEnabled
    }

    /// `PUT /metrics/enabled`
    public func setMetricsEnabled(_ enabled: Bool) async throws {
        try await sendNoContent("PUT", "metrics/enabled", body: ["metricsEnabled": enabled])
    }

    // MARK: - Transport

    private func escape(_ component: String) -> String {
        component.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? component
    }

    private func makeRequest(_ method: String, _ path: String, body: [String: Any]?) throws -> URLRequest {
        guard let url = URL(string: baseURLString + "/" + path) else {
            throw OutlineAPIError(message: "Invalid request path.")
        }
        var request = URLRequest(url: url)
        request.httpMethod = method
        if let body {
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.httpBody = try JSONSerialization.data(withJSONObject: body)
        }
        return request
    }

    private func perform(_ request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: request)
        } catch {
            throw OutlineAPIError(message: friendlyTransportMessage(error))
        }
        guard let http = response as? HTTPURLResponse else {
            throw OutlineAPIError(message: "Unexpected response from server.")
        }
        guard (200..<300).contains(http.statusCode) else {
            let body = try? decoder.decode(APIErrorBody.self, from: data)
            let message = body?.message ?? "Request failed (HTTP \(http.statusCode))."
            throw OutlineAPIError(message: message, statusCode: http.statusCode, code: body?.code)
        }
        return (data, http)
    }

    private func send<T: Decodable>(_ method: String, _ path: String, decoding type: T.Type) async throws -> T {
        let (data, _) = try await perform(try makeRequest(method, path, body: nil))
        do {
            return try decoder.decode(T.self, from: data)
        } catch {
            throw OutlineAPIError(message: "Could not read the server's response.")
        }
    }

    private func sendNoContent(_ method: String, _ path: String, body: [String: Any]? = nil) async throws {
        _ = try await perform(try makeRequest(method, path, body: body))
    }

    private func friendlyTransportMessage(_ error: Error) -> String {
        let ns = error as NSError
        switch ns.code {
        case NSURLErrorServerCertificateUntrusted,
             NSURLErrorSecureConnectionFailed,
             NSURLErrorCancelled:
            return "Could not verify the server certificate. Check that the management key (certSha256) matches this server."
        case NSURLErrorTimedOut:
            return "The server did not respond. Check the host and that the management port is reachable."
        case NSURLErrorCannotConnectToHost, NSURLErrorCannotFindHost, NSURLErrorNetworkConnectionLost:
            return "Could not reach the server. Check the host and port."
        default:
            return ns.localizedDescription
        }
    }
}
