import Foundation

struct CredentialCaptureResult: Sendable {
    var capturedArtifacts: [CapturedArtifact]
    var keychainReferences: [KeychainReference]
    var storageMode: CredentialStorageMode
    var warnings: [String]
}

struct ProfileValidationResult: Sendable {
    var isValid: Bool
    var warnings: [String]
    var requiresReauthentication: Bool
}

struct CredentialRestoreResult: Sendable {
    var warnings: [String]
    var requiresReauthentication: Bool
}

struct CredentialCheckpoint: Sendable {
    var id: UUID
    var rootDirectoryPath: String
    var fileBackupDirectoryPath: String?
    var createdAt: Date
    var warnings: [String]

    init(
        id: UUID = UUID(),
        rootDirectoryPath: String,
        fileBackupDirectoryPath: String? = nil,
        createdAt: Date = Date(),
        warnings: [String] = []
    ) {
        self.id = id
        self.rootDirectoryPath = rootDirectoryPath
        self.fileBackupDirectoryPath = fileBackupDirectoryPath
        self.createdAt = createdAt
        self.warnings = warnings
    }

    var rootDirectoryURL: URL {
        URL(fileURLWithPath: rootDirectoryPath, isDirectory: true)
    }

    var fileBackupDirectoryURL: URL? {
        fileBackupDirectoryPath.map { URL(fileURLWithPath: $0, isDirectory: true) }
    }
}

protocol CredentialStore {
    func captureCurrentState(into profileDirectory: URL, environment: CodexInstallation) throws -> CredentialCaptureResult
    func validate(profile: CodexProfile, environment: CodexInstallation) throws -> ProfileValidationResult
    func backupCurrentState(to checkpointDirectory: URL, environment: CodexInstallation) throws -> CredentialCheckpoint
    func restore(profile: CodexProfile, checkpoint: CredentialCheckpoint?, environment: CodexInstallation) throws -> CredentialRestoreResult
    func rollback(using checkpoint: CredentialCheckpoint, environment: CodexInstallation) throws
}
