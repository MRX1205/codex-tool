import Foundation
import XCTest
@testable import CodexAccountSwitcher

final class QuotaServiceTests: XCTestCase {
    func testParseLatestSnapshotFromSessionsJSONL() throws {
        let temporaryDirectory = try TemporaryDirectory()
        let fileManager = FileManager.default
        let paths = FileSystemPaths(homeDirectoryURL: temporaryDirectory.url)
        let sessionsDirectory = paths.codexSessionsDirectoryURL
            .appendingPathComponent("2026/04/07", isDirectory: true)
        try fileManager.createDirectory(at: sessionsDirectory, withIntermediateDirectories: true)

        let jsonLine = """
        {"timestamp":"2026-04-07T12:00:00.000Z","type":"event_msg","payload":{"type":"token_count","rate_limits":{"primary":{"used_percent":12.0,"window_minutes":300,"resets_at":1775556000},"secondary":{"used_percent":34.0,"window_minutes":10080,"resets_at":1776120000},"credits":{"has_credits":true,"unlimited":false,"balance":19.5},"plan_type":"team"}}}
        """
        try Data("\(jsonLine)\n".utf8).write(to: sessionsDirectory.appendingPathComponent("session.jsonl"))

        let service = QuotaService()
        let snapshot = try XCTUnwrap(service.parseLatestSnapshot(from: paths.codexSessionsDirectoryURL))

        XCTAssertEqual(snapshot.planType, "team")
        XCTAssertEqual(snapshot.primaryWindow?.windowMinutes, 300)
        XCTAssertEqual(snapshot.primaryWindow?.usedPercent, 12.0)
        XCTAssertEqual(snapshot.secondaryWindow?.windowMinutes, 10080)
        XCTAssertEqual(snapshot.secondaryWindow?.usedPercent, 34.0)
        XCTAssertEqual(snapshot.credits?.balance, 19.5)
    }

    func testDeriveStateIncludesMaskedAccountIdentity() throws {
        let temporaryDirectory = try TemporaryDirectory()
        let fileManager = FileManager.default
        let paths = FileSystemPaths(homeDirectoryURL: temporaryDirectory.url)
        try fileManager.createDirectory(at: paths.codexHomeDirectoryURL, withIntermediateDirectories: true)

        let auth = """
        {"auth_mode":"chatgpt","tokens":{"account_id":"acct_1234567890abcdef"}}
        """
        try Data(auth.utf8).write(to: paths.codexHomeDirectoryURL.appendingPathComponent("auth.json"))

        let service = QuotaService()
        let state = service.deriveState(from: paths.codexHomeDirectoryURL, source: .capture)

        XCTAssertEqual(state.identitySummary, "CHATGPT 登录")
        XCTAssertEqual(state.maskedAccountID, "acct••••cdef")
        XCTAssertEqual(state.quotaStatus, .unavailable)
    }
}
