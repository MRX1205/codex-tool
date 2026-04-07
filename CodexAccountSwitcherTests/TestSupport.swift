import Foundation
@testable import CodexAccountSwitcher

final class TemporaryDirectory {
    let url: URL
    private let fileManager = FileManager.default

    init() throws {
        url = fileManager.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try fileManager.createDirectory(at: url, withIntermediateDirectories: true)
    }

    deinit {
        try? fileManager.removeItem(at: url)
    }
}

func makeInstallation(paths: FileSystemPaths, appURL: URL? = URL(fileURLWithPath: "/Applications/Codex.app")) -> CodexInstallation {
    CodexInstallation(
        appURL: appURL,
        bundleIdentifier: "com.openai.codex",
        version: "1.0",
        codexHomeURL: paths.codexHomeDirectoryURL,
        codexHomeExists: true,
        codexAppSupportURL: paths.codexAppSupportDirectoryURL,
        codexAppSupportExists: false,
        authMode: "chatgpt",
        currentCredentialMode: .fileBacked,
        issues: []
    )
}

final class MemoryLogger: SecureLogging {
    let logFileURL: URL
    private(set) var entries: [String] = []

    init(logFileURL: URL = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)) {
        self.logFileURL = logFileURL
    }

    func log(_ level: SecureLogger.LogLevel, _ message: String, metadata: [String: String]) {
        entries.append("[\(level.rawValue)] \(message)")
    }

    func recentEntries(limit: Int) -> [String] {
        Array(entries.suffix(limit))
    }
}

final class StaticDetector: CodexInstallationDetecting {
    var installation: CodexInstallation

    init(installation: CodexInstallation) {
        self.installation = installation
    }

    func detect() -> CodexInstallation {
        installation
    }
}

final class MockProcessController: CodexProcessControlling {
    var running = false
    var terminateError: Error?
    var terminated = false
    var relaunched = false

    func isRunning(bundleIdentifier: String) -> Bool {
        running
    }

    func terminateIfRunning(bundleIdentifier: String, timeout: TimeInterval) async throws {
        if let terminateError {
            throw terminateError
        }
        terminated = true
        running = false
    }

    func relaunch(appURL: URL) throws {
        relaunched = true
    }
}

final class MockCredentialStore: CredentialStore {
    var captureResult = CredentialCaptureResult(capturedArtifacts: [], keychainReferences: [], storageMode: .fileBacked, warnings: [])
    var validationResult = ProfileValidationResult(isValid: true, warnings: [], requiresReauthentication: false)
    var backupResult = CredentialCheckpoint(rootDirectoryPath: FileManager.default.temporaryDirectory.path)
    var restoreResult = CredentialRestoreResult(warnings: [], requiresReauthentication: false)
    var captureError: Error?
    var validateError: Error?
    var backupError: Error?
    var restoreError: Error?
    var rollbackError: Error?
    private(set) var rollbackCalled = false
    private(set) var backupCalled = false

    func captureCurrentState(into profileDirectory: URL, environment: CodexInstallation) throws -> CredentialCaptureResult {
        if let captureError {
            throw captureError
        }
        return captureResult
    }

    func validate(profile: CodexProfile, environment: CodexInstallation) throws -> ProfileValidationResult {
        if let validateError {
            throw validateError
        }
        return validationResult
    }

    func backupCurrentState(to checkpointDirectory: URL, environment: CodexInstallation) throws -> CredentialCheckpoint {
        if let backupError {
            throw backupError
        }
        backupCalled = true
        return CredentialCheckpoint(
            rootDirectoryPath: checkpointDirectory.path,
            fileBackupDirectoryPath: checkpointDirectory.appendingPathComponent("file-backup", isDirectory: true).path
        )
    }

    func restore(profile: CodexProfile, checkpoint: CredentialCheckpoint?, environment: CodexInstallation) throws -> CredentialRestoreResult {
        if let restoreError {
            throw restoreError
        }
        return restoreResult
    }

    func rollback(using checkpoint: CredentialCheckpoint, environment: CodexInstallation) throws {
        rollbackCalled = true
        if let rollbackError {
            throw rollbackError
        }
    }
}
