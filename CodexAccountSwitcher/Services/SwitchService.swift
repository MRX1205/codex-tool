import Foundation

struct SwitchOutcome: Sendable {
    var warnings: [String]
    var requiresReauthentication: Bool
    var transactionRecord: SwitchTransactionRecord
}

protocol SwitchTransactionCoordinating {
    func switchProfile(
        to target: CodexProfile,
        from currentActiveProfile: CodexProfile?,
        progress: @escaping @Sendable (SwitchPhase, String) -> Void
    ) async throws -> SwitchOutcome
}

final class SwitchService: SwitchTransactionCoordinating {
    private let detector: CodexInstallationDetecting
    private let processController: CodexProcessControlling
    private let credentialStore: CredentialStore
    private let repository: ProfileRepositoryProtocol
    private let logger: SecureLogging
    private let fileManager: FileManager

    init(
        detector: CodexInstallationDetecting,
        processController: CodexProcessControlling,
        credentialStore: CredentialStore,
        repository: ProfileRepositoryProtocol,
        logger: SecureLogging,
        fileManager: FileManager = .default
    ) {
        self.detector = detector
        self.processController = processController
        self.credentialStore = credentialStore
        self.repository = repository
        self.logger = logger
        self.fileManager = fileManager
    }

    func switchProfile(
        to target: CodexProfile,
        from currentActiveProfile: CodexProfile?,
        progress: @escaping @Sendable (SwitchPhase, String) -> Void
    ) async throws -> SwitchOutcome {
        var environment = detector.detect()
        guard environment.isInstalled, environment.appURL != nil else {
            throw AppError.codexNotInstalled
        }

        let checkpointRoot = repository.paths.transactionsDirectoryURL.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try fileManager.createDirectory(at: checkpointRoot, withIntermediateDirectories: true)

        var record = SwitchTransactionRecord(
            sourceProfileID: currentActiveProfile?.id,
            targetProfileID: target.id,
            phase: .idle,
            message: SwitchPhase.idle.displayMessage,
            checkpointDirectoryPath: checkpointRoot.path
        )
        var stateMachine = SwitchStateMachine()

        func update(_ phase: SwitchPhase, _ message: String? = nil, warnings: [String]? = nil) throws {
            try stateMachine.transition(to: phase)
            record.advance(to: phase, message: message, warnings: warnings)
            try repository.saveActiveTransaction(record)
            try repository.saveLastTransaction(record)
            progress(phase, record.message)
            logger.log(.info, record.message, metadata: [
                "phase": phase.rawValue,
                "targetProfileID": target.id.uuidString
            ])
        }

        var checkpoint: CredentialCheckpoint?

        do {
            try update(.validatingEnvironment)
            let validation = try credentialStore.validate(profile: target, environment: environment)
            if !validation.isValid {
                throw AppError.invalidProfile(validation.warnings.joined(separator: "\n"))
            }

            try update(.closingCodex)
            try await processController.terminateIfRunning(bundleIdentifier: environment.bundleIdentifier, timeout: 12)

            try update(.snapshottingCurrent)
            checkpoint = try credentialStore.backupCurrentState(to: checkpointRoot, environment: environment)

            try update(.preparingRestore)
            try update(.restoringFiles)
            let restoreResult = try credentialStore.restore(profile: target, checkpoint: checkpoint, environment: environment)

            if !target.keychainReferences.isEmpty {
                try update(.restoringKeychainBindings)
            }

            environment = detector.detect()
            try update(.verifyingRestoredState)
            let restoredValidation = try credentialStore.validate(profile: target, environment: environment)
            let warnings = restoreResult.warnings + restoredValidation.warnings

            try update(.relaunchingCodex)
            if let appURL = environment.appURL {
                try processController.relaunch(appURL: appURL)
            }

            try update(.completed, warnings: warnings)
            try repository.clearActiveTransaction()

            return SwitchOutcome(
                warnings: warnings,
                requiresReauthentication: restoreResult.requiresReauthentication || restoredValidation.requiresReauthentication,
                transactionRecord: record
            )
        } catch {
            logger.log(.error, "Switch failed: \(error.localizedDescription)", metadata: [
                "targetProfileID": target.id.uuidString
            ])

            if let checkpoint {
                do {
                    record.rollbackAttempted = true
                    try update(.rollingBack)
                    try credentialStore.rollback(using: checkpoint, environment: environment)
                } catch {
                    record.errorDescription = error.localizedDescription
                    record.advance(to: .failed, message: AppError.rollbackFailed(error.localizedDescription).localizedDescription)
                    try? repository.saveLastTransaction(record)
                    try? repository.clearActiveTransaction()
                    throw AppError.rollbackFailed(error.localizedDescription)
                }
            }

            record.errorDescription = error.localizedDescription
            record.advance(to: .failed, message: error.localizedDescription)
            try? repository.saveLastTransaction(record)
            try? repository.clearActiveTransaction()
            progress(.failed, record.message)
            throw error
        }
    }
}
