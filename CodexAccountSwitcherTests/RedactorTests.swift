import XCTest
@testable import CodexAccountSwitcher

final class RedactorTests: XCTestCase {
    func testRedactsTokensAndBearerHeaders() {
        let redactor = Redactor()
        let input = #"Bearer abc123456 access_token":"sekret" refresh_token=abc cookie: mycookie value /tmp/auth.json"#
        let output = redactor.redact(input)

        XCTAssertFalse(output.contains("abc123456"))
        XCTAssertFalse(output.contains("sekret"))
        XCTAssertFalse(output.contains("mycookie"))
        XCTAssertTrue(output.contains("[REDACTED]"))
        XCTAssertTrue(output.contains("/tmp/auth.json"))
    }

    func testRedactsMetadataDictionary() {
        let redactor = Redactor()
        let output = redactor.redact(metadata: [
            "authorization": "Bearer topsecret",
            "path": "/Users/test/.codex/auth.json"
        ])

        XCTAssertEqual(output["authorization"], "Bearer [REDACTED]")
        XCTAssertEqual(output["path"], "/Users/test/.codex/auth.json")
    }
}
