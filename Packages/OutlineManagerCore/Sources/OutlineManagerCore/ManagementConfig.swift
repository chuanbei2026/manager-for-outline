import Foundation

/// The "management API access" config Outline prints when a server is created,
/// and which Outline Manager imports to connect:
///
/// ```json
/// {"apiUrl":"https://1.2.3.4:1234/3pQ4jf6qSr5WVeMO0XOo4z","certSha256":"ABCD...EF"}
/// ```
///
/// `apiUrl` is the base URL of the management API (host, management port, and a
/// secret path). `certSha256` is the uppercase hex SHA-256 fingerprint of the
/// server's self-signed TLS certificate, used for pinning (see
/// ``CertPinningDelegate``).
public struct ManagementConfig: Codable, Sendable, Equatable, Hashable {
    public var apiUrl: String
    public var certSha256: String

    public init(apiUrl: String, certSha256: String) {
        self.apiUrl = apiUrl
        self.certSha256 = certSha256
    }

    /// The host portion of `apiUrl`, for display (e.g. "1.2.3.4").
    public var host: String? {
        URLComponents(string: apiUrl)?.host
    }

    /// The config of the built-in demo server, which is backed by
    /// ``MockOutlineClient`` instead of a real network endpoint.
    public static let demo = ManagementConfig(apiUrl: "demo://outline.example", certSha256: "DEMO")

    /// Whether this config is the built-in demo server (no networking).
    public var isDemo: Bool { apiUrl.hasPrefix("demo://") }

    /// The normalized (uppercase, colon-free) fingerprint used for comparison.
    public var normalizedCertSha256: String {
        certSha256
            .replacingOccurrences(of: ":", with: "")
            .replacingOccurrences(of: " ", with: "")
            .uppercased()
    }

    /// Parse a management config from pasted text. Accepts either the raw JSON
    /// object or a larger string that contains it (for example the whole
    /// "To manage your Outline server, please copy the following line ... {json}"
    /// message the install script prints). Returns `nil` if no valid config is
    /// found.
    public static func parse(fromPastedText text: String) -> ManagementConfig? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)

        // Fast path: the text is exactly the JSON object.
        if let config = decode(trimmed) {
            return config
        }

        // Otherwise, scan for the first balanced {...} block that decodes.
        guard let start = trimmed.firstIndex(of: "{") else { return nil }
        var depth = 0
        var idx = start
        while idx < trimmed.endIndex {
            let ch = trimmed[idx]
            if ch == "{" { depth += 1 }
            if ch == "}" {
                depth -= 1
                if depth == 0 {
                    let candidate = String(trimmed[start...idx])
                    if let config = decode(candidate) {
                        return config
                    }
                    // keep scanning for a later block
                    if let next = trimmed[trimmed.index(after: idx)...].firstIndex(of: "{") {
                        idx = next
                        depth = 0
                        continue
                    } else {
                        return nil
                    }
                }
            }
            idx = trimmed.index(after: idx)
        }
        return nil
    }

    private static func decode(_ json: String) -> ManagementConfig? {
        guard let data = json.data(using: .utf8),
              let config = try? JSONDecoder().decode(ManagementConfig.self, from: data),
              !config.apiUrl.isEmpty,
              !config.certSha256.isEmpty,
              URL(string: config.apiUrl) != nil else {
            return nil
        }
        return config
    }
}
