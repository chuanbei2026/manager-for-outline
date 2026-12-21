import XCTest
import CryptoKit
@testable import OutlineManagerCore

final class ManagementConfigTests: XCTestCase {
    func testParsesRawJSON() {
        let text = #"{"apiUrl":"https://1.2.3.4:1234/3pQ4jf6qSr5WVeMO0XOo4z","certSha256":"AB12CD"}"#
        let config = ManagementConfig.parse(fromPastedText: text)
        XCTAssertEqual(config?.apiUrl, "https://1.2.3.4:1234/3pQ4jf6qSr5WVeMO0XOo4z")
        XCTAssertEqual(config?.certSha256, "AB12CD")
        XCTAssertEqual(config?.host, "1.2.3.4")
    }

    func testParsesFromSurroundingInstallMessage() {
        let text = """
        To manage your Outline server, please copy the following line (including the curly
        brackets) into Step 2 of the Outline Manager interface:

        {"apiUrl":"https://9.9.9.9:443/abcDEF","certSha256":"ab:cd:ef"}
        """
        let config = ManagementConfig.parse(fromPastedText: text)
        XCTAssertEqual(config?.apiUrl, "https://9.9.9.9:443/abcDEF")
        XCTAssertEqual(config?.normalizedCertSha256, "ABCDEF")
    }

    func testRejectsGarbage() {
        XCTAssertNil(ManagementConfig.parse(fromPastedText: "not a config"))
        XCTAssertNil(ManagementConfig.parse(fromPastedText: #"{"foo":"bar"}"#))
    }

    func testNormalizesFingerprint() {
        let config = ManagementConfig(apiUrl: "https://h/p", certSha256: "aa:bb:cc")
        XCTAssertEqual(config.normalizedCertSha256, "AABBCC")
    }
}

final class ByteFormatTests: XCTestCase {
    func testParseWithUnits() {
        XCTAssertEqual(ByteFormat.parse("500 MB"), 500 * 1024 * 1024)
        XCTAssertEqual(ByteFormat.parse("1.5gb"), Int64(1.5 * 1024 * 1024 * 1024))
        XCTAssertEqual(ByteFormat.parse("100", defaultUnit: .gb), 100 * 1024 * 1024 * 1024)
    }

    func testParseRejectsNegativeAndEmpty() {
        XCTAssertNil(ByteFormat.parse(""))
        XCTAssertNil(ByteFormat.parse("-5 GB"))
        XCTAssertNil(ByteFormat.parse("abc"))
    }
}

final class CertPinningTests: XCTestCase {
    func testSha256HexMatchesCryptoKit() {
        let data = Data("hello".utf8)
        let expected = SHA256.hash(data: data).map { String(format: "%02X", $0) }.joined()
        XCTAssertEqual(CertPinningDelegate.sha256Hex(ofDER: data), expected)
        XCTAssertEqual(CertPinningDelegate.sha256Hex(ofDER: data).count, 64)
    }
}

final class AccessKeyTests: XCTestCase {
    func testDisplayNameFallsBackToKeyId() {
        XCTAssertEqual(AccessKey(id: "7").displayName, "Key 7")
        XCTAssertEqual(AccessKey(id: "7", name: "Alice").displayName, "Alice")
        XCTAssertEqual(AccessKey(id: "7", name: "   ").displayName, "Key 7")
    }
}
