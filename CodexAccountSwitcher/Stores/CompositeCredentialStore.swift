import Foundation

final class CompositeCredentialStore: CredentialStore {
    private let fileStore: CredentialStore
    private let keychainStore: CredentialStore

    init(fileStore: CredentialStore, keychainStore: CredentialStore) {
        self.fileStore = fileStore
        self.keychainStore = keychainStore
    }

    func captureCurrentState(into profileDirectory: URL, environment: CodexInstallation) throws -> CredentialCaptureResult {
        let fileResult = try fileStore.captureCurrentState(into: profileDirectory, environment: environment)
        let keychainResult = try keychainStore.captureCurrentState(into: profileDirectory, environment: environment)

        return CredentialCaptureResult(
            capturedArtifacts: fileResult.capturedArtifacts + keychainResult.capturedArtifacts,
            keychainReferences: keychainResult.keychainReferences,
            storageMode: Self.resolveStorageMode(fileArtifacts: fileResult.capturedArtifacts, keychainReferences: keychainResult.keychainReferences),
            warnings: fileResult.warnings + keychainResult.warnings
        )
    }

    func validate(profile: CodexProfile, environment: CodexInstallation) throws -> ProfileValidationResult {
        let fileValidation = try fileStore.validate(profile: profile, environment: environment)
        let keychainValidation = try keychainStore.validate(profile: profile, environment: environment)

        return ProfileValidationResult(
            isValid: fileValidation.isValid && keychainValidation.isValid,
            warnings: fileValidation.warnings + keychainValidation.warnings,
            requiresReauthentication: fileValidation.requiresReauthentication || keychainValidation.requiresReauthentication
        )
    }

    func backupCurrentState(to checkpointDirectory: URL, environment: CodexInstallation) throws -> CredentialCheckpoint {
        let fileCheckpoint = try fileStore.backupCurrentState(to: checkpointDirectory, environment: environment)
        let keychainCheckpoint = try keychainStore.backupCurrentState(to: checkpointDirectory, environment: environment)

        return CredentialCheckpoint(
            id: fileCheckpoint.id,
            rootDirectoryPath: checkpointDirectory.path,
            fileBackupDirectoryPath: fileCheckpoint.fileBackupDirectoryPath,
            createdAt: fileCheckpoint.createdAt,
            warnings: fileCheckpoint.warnings + keychainCheckpoint.warnings
        )
    }

    func restore(profile: CodexProfile, checkpoint: CredentialCheckpoint?, environment: CodexInstallation) throws -> CredentialRestoreResult {
        let fileRestore = try fileStore.restore(profile: profile, checkpoint: checkpoint, environment: environment)
        let keychainRestore = try keychainStore.restore(profile: profile, checkpoint: checkpoint, environment: environment)

        return CredentialRestoreResult(
            warnings: fileRestore.warnings + keychainRestore.warnings,
            requiresReauthentication: fileRestore.requiresReauthentication || keychainRestore.requiresReauthentication
        )
    }

    func rollback(using checkpoint: CredentialCheckpoint, environment: CodexInstallation) throws {
        try keychainStore.rollback(using: checkpoint, environment: environment)
        try fileStore.rollback(using: checkpoint, environment: environment)
    }

    private static func resolveStorageMode(fileArtifacts: [CapturedArtifact], keychainReferences: [KeychainReference]) -> CredentialStorageMode {
        switch (fileArtifacts.isEmpty, keychainReferences.isEmpty) {
        case (false, false):
            .mixed
        case (false, true):
            .fileBacked
        case (true, false):
            .keychainBacked
        case (true, true):
            .fileBacked
        }
    }
}
