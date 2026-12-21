import Foundation

/// Byte-count formatting shared by the UI, so data usage and limits read the
/// same way everywhere.
public enum ByteFormat {
    /// e.g. "1.2 GB", "0 B". Uses the binary convention of the OS formatter
    /// (`ByteCountFormatter`), matching Files and Settings. Zero is rendered as
    /// "0 B" rather than the formatter's default word form ("Zero KB").
    public static func string(_ bytes: Int64) -> String {
        if bytes == 0 { return "0 B" }
        return formatter.string(fromByteCount: bytes)
    }

    private static let formatter: ByteCountFormatter = {
        let f = ByteCountFormatter()
        f.countStyle = .binary
        f.allowsNonnumericFormatting = false
        return f
    }()

    /// Parse a human amount with a unit into bytes, for data-limit entry.
    /// Accepts e.g. "500 MB", "1.5gb", "100". A bare number is treated as `unit`.
    public static func parse(_ text: String, defaultUnit unit: Unit = .gb) -> Int64? {
        let lower = text.lowercased().trimmingCharacters(in: .whitespaces)
        guard !lower.isEmpty else { return nil }

        let suffixes: [(String, Unit)] = [
            ("tb", .tb), ("gb", .gb), ("mb", .mb), ("kb", .kb), ("b", .b),
        ]
        var number = lower
        var chosen = unit
        for (suffix, u) in suffixes where lower.hasSuffix(suffix) {
            number = String(lower.dropLast(suffix.count)).trimmingCharacters(in: .whitespaces)
            chosen = u
            break
        }
        guard let value = Double(number), value >= 0 else { return nil }
        return Int64(value * chosen.multiplier)
    }

    public enum Unit: String, CaseIterable, Sendable {
        case b, kb, mb, gb, tb

        public var multiplier: Double {
            switch self {
            case .b:  return 1
            case .kb: return 1024
            case .mb: return 1024 * 1024
            case .gb: return 1024 * 1024 * 1024
            case .tb: return 1024 * 1024 * 1024 * 1024
            }
        }

        public var label: String { rawValue.uppercased() }
    }
}
