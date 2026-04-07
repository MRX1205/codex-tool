import Foundation
import XCTest
@testable import CodexAccountSwitcher

final class FileBackedCredentialStoreTests: XCTestCase {
    func testCaptureCopiesAllowlistedFiles() throws {
        let temporaryDirectory = try TemporaryDirectory()
        let fileManager = FileManager.default
        let paths = FileSystemPaths(homeDirectoryURL: temporaryDirectory.url)
        try fileManager.createDirectory(at: paths.codexHomeDirectoryURL, withIntermediateDirectories: true)
        try Data(#"{"auth_mode":"chatgpt","tokens":{"access_token":"abc"}}"#.utf8).write(to: paths.codexHomeDirectoryURL.appendingPathComponent("auth.json"))
        try Data(#"model = "gpt-5.4""#.utf8).write(to: paths.codexHomeDirectoryURL.appendingPathComponent("config.toml"))
        try Data("{}".utf8).write(to: paths.codexHomeDirectoryURL.appendingPathComponent(".codex-global-state.json"))

        let store = FileBackedCredentialStore(paths: paths)
        let profileDirectory = paths.profileDirectory(for: UUID())
        try fileManager.createDirectory(at: profileDirectory, withIntermediateDirectories: true)
        let result = try store.captureCurrentState(into: profileDirectory, environment: makeInstallation(paths: paths))

        XCTAssertEqual(result.capturedArtifacts.count, 3)
        XCTAssertTrue(fileManager.fileExists(atPath: profileDirectory.appendingPathComponent("snapshots/codex-home/auth.json").path))
        XCTAssertTrue(fileManager.fileExists(atPath: profileDirectory.appendingPathComponent("snapshots/codex-home/config.toml").path))
    }

    func testRestoreAndRollbackRoundTripManagedFiles() throws {
        let temporaryDirectory = try TemporaryDirectory()
        let fileManager = FileManager.default
        let paths = FileSystemPaths(homeDirectoryURL: temporaryDirectory.url)
        try fileManager.createDirectory(at: paths.codexHomeDirectoryURL, withIntermediateDirectories: true)

        let authURL = paths.codexHomeDirectoryURL.appendingPathComponent("auth.json")
        let configURL = paths.codexHomeDirectoryURL.appendingPathComponent("config.toml")
        try Data(#"{"auth_mode":"chatgpt","tokens":{"access_token":"current"}}"#.utf8).write(to: authURL)
        try Data(#"model = "current""#.utf8).write(to: configURL)

        let profile = CodexProfile(
            name: "Business",
            accountType: .business,
            profileDirectoryPath: paths.profileDirectory(for: UUID()).path
        )
        try fileManager.createDirectory(at: profile.snapshotDirectoryURL, withIntermediateDirectories: true)
        try Data(#"{"auth_mode":"chatgpt","tokens":{"access_token":"target"}}"#.utf8).write(to: profile.snapshotDirectoryURL.appendingPathComponent("auth.json"))
        try Data(#"model = "target""#.utf8).write(to: profile.snapshotDirectoryURL.appendingPathComponent("config.toml"))

        let store = FileBackedCredentialStore(paths: paths)
        let checkpointDirectory = temporaryDirectory.url.appendingPathComponent("checkpoint", isDirectory: true)
        try fileManager.createDirectory(at: checkpointDirectory, withIntermediateDirectories: true)
        let checkpoint = try store.backupCurrentState(to: checkpointDirectory, environment: makeInstallation(paths: paths))

        _ = try store.restore(profile: profile, checkpoint: checkpoint, environment: makeInstallation(paths: paths))
        XCTAssertTrue((try String(contentsOf: authURL)).contains("target"))
        XCTAssertTrue((try String(contentsOf: configURL)).contains("target"))

        try store.rollback(using: checkpoint, environment: makeInstallation(paths: paths))
        XCTAssertTrue((try String(contentsOf: authURL)).contains("current"))
        XCTAssertTrue((try String(contentsOf: configURL)).contains("current"))
    }

    func testCaptureFailsWhenRequiredFileMissing() throws {
        let temporaryDirectory = try TemporaryDirectory()
        let fileManager = FileManager.default
        let paths = FileSystemPaths(homeDirectoryURL: temporaryDirectory.url)
        try fileManager.createDirectory(at: paths.codexHomeDirectoryURL, withIntermediateDirectories: true)
        try Data(#"model = "gpt-5.4""#.utf8).write(to: paths.codexHomeDirectoryURL.appendingPathComponent("config.toml"))

        let store = FileBackedCredentialStore(paths: paths)
        let profileDirectory = paths.profileDirectory(for: UUID())
        try fileManager.createDirectory(at: profileDirectory, withIntermediateDirectories: true)

        XCTAssertThrowsError(try store.captureCurrentState(into: profileDirectory, environment: makeInstallation(paths: paths))) { error in
            guard case AppError.requiredFileMissing(let path) = error else {
                return XCTFail("Unexpected error \(error)")
            }
            XCTAssertEqual(path, "auth.json")
        }
    }
}
