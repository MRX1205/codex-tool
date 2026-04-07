import Foundation
import XCTest
@testable import CodexAccountSwitcher

final class QuotaProbeRunnerTests: XCTestCase {
    private final class MockExecutor: CLIProcessRunning, @unchecked Sendable {
        var receivedEnvironment: [String: String] = [:]
        var receivedDirectory: URL?
        var receivedArguments: [String] = []
        var result = CLIExecutionResult(
            terminationStatus: 0,
            standardOutput: """
            {"timestamp":"2026-04-07T12:30:00.000Z","type":"event_msg","payload":{"type":"token_count","rate_limits":{"primary":{"used_percent":20.0,"window_minutes":300,"resets_at":1775557800},"secondary":{"used_percent":40.0,"window_minutes":10080,"resets_at":1776121800},"credits":{"has_credits":false,"unlimited":false,"balance":null},"plan_type":"plus"}}}
            """,
            standardError: ""
        )

        func run(
            arguments: [String],
            environment: [String: String],
            currentDirectoryURL: URL,
            timeout: TimeInterval
        ) throws -> CLIExecutionResult {
            receivedArguments = arguments
            receivedEnvironment = environment
            receivedDirectory = currentDirectoryURL
            return result
        }
    }

    func testProbeUsesIsolatedCodexHomeAndParsesQuota() async throws {
        let temporaryDirectory = try TemporaryDirectory()
        let fileManager = FileManager.default
        let logger = MemoryLogger()
        let executor = MockExecutor()
        let service = QuotaService()
        let profileDirectory = temporaryDirectory.url.appendingPathComponent(UUID().uuidString, isDirectory: true)
        let snapshotDirectory = profileDirectory.appendingPathComponent("snapshots/codex-home", isDirectory: true)

        try fileManager.createDirectory(at: snapshotDirectory, withIntermediateDirectories: true)
        try Data(#"{"auth_mode":"chatgpt","tokens":{"account_id":"acct_1234567890abcdef"}}"#.utf8)
            .write(to: snapshotDirectory.appendingPathComponent("auth.json"))
        try Data(#"model = "gpt-5.4""#.utf8)
            .write(to: snapshotDirectory.appendingPathComponent("config.toml"))

        let mockBinDirectory = temporaryDirectory.url.appendingPathComponent("mock-bin", isDirectory: true)
        let mockCodex = mockBinDirectory.appendingPathComponent("codex")
        try fileManager.createDirectory(at: mockBinDirectory, withIntermediateDirectories: true)
        try Data("#!/bin/sh\nexit 0\n".utf8).write(to: mockCodex)
        try fileManager.setAttributes([.posixPermissions: 0o755], ofItemAtPath: mockCodex.path)

        let profile = CodexProfile(
            name: "个人 2",
            accountType: .personal,
            profileDirectoryPath: profileDirectory.path
        )

        let runner = QuotaProbeRunner(
            fileManager: fileManager,
            logger: logger,
            executor: executor,
            quotaService: service,
            baseEnvironment: ["PATH": "/usr/bin:/bin"],
            preferredSearchPaths: [mockBinDirectory.path]
        )

        let result = try await runner.probe(profile: profile)

        XCTAssertEqual(result.derivedState.quotaSnapshot?.planType, "plus")
        XCTAssertEqual(result.derivedState.quotaSnapshot?.primaryWindow?.usedPercent, 20.0)
        XCTAssertEqual(result.derivedState.maskedAccountID, "acct••••cdef")
        XCTAssertEqual(executor.receivedArguments.first, mockCodex.path)
        XCTAssertNotEqual(executor.receivedEnvironment["CODEX_HOME"], profile.snapshotDirectoryURL.path)
        XCTAssertTrue(executor.receivedEnvironment["CODEX_HOME"]?.contains("CodexAccountSwitcher-Probe-") == true)
        XCTAssertTrue(executor.receivedEnvironment["PATH"]?.contains(mockBinDirectory.path) == true)
        XCTAssertEqual(executor.receivedDirectory?.lastPathComponent, "workspace")
    }
}
