import Foundation

final class ProfileManager {
    private let repository: ProfileRepositoryProtocol
    private let credentialStore: CredentialStore
    private let detector: CodexInstallationDetecting
    private let quotaService: QuotaService
    private let logger: SecureLogging

    init(
        repository: ProfileRepositoryProtocol,
        credentialStore: CredentialStore,
        detector: CodexInstallationDetecting,
        quotaService: QuotaService,
        logger: SecureLogging
    ) {
        self.repository = repository
        self.credentialStore = credentialStore
        self.detector = detector
        self.quotaService = quotaService
        self.logger = logger
    }

    func loadProfiles() throws -> [CodexProfile] {
        try repository.loadProfiles()
    }

    func captureCurrentState(
        name: String,
        accountType: AccountType,
        notes: String?,
        supplementalSnapshotEnabled: Bool,
        existingProfileID: UUID? = nil
    ) throws -> [CodexProfile] {
        let environment = detector.detect()
        guard environment.codexHomeExists else {
            throw AppError.codexHomeMissing(environment.codexHomeURL)
        }

        let allProfiles = try repository.loadProfiles()
        let profileID = existingProfileID ?? UUID()
        let profileDirectory = try repository.createProfileDirectory(for: profileID)
        let captureResult = try credentialStore.captureCurrentState(into: profileDirectory, environment: environment)

        var profile = allProfiles.first(where: { $0.id == profileID }) ??
            CodexProfile(
                id: profileID,
                name: name,
                accountType: accountType,
                notes: notes,
                profileDirectoryPath: profileDirectory.path
            )

        profile.name = name
        profile.accountType = accountType
        profile.notes = notes
        profile.profileDirectoryPath = profileDirectory.path
        profile.supplementalSnapshotEnabled = supplementalSnapshotEnabled
        profile.credentialStorageMode = captureResult.storageMode
        profile.capturedArtifacts = captureResult.capturedArtifacts
        profile.keychainReferences = captureResult.keychainReferences
        profile.requiresReauthentication = false
        profile.healthStatus = .healthy
        profile.applyDerivedState(quotaService.deriveState(from: environment.codexHomeURL, source: .capture))
        profile.touch()

        var updatedProfiles = allProfiles.filter { $0.id != profileID }
        updatedProfiles.append(profile)
        updatedProfiles.sort { $0.createdAt < $1.createdAt }
        try repository.saveProfiles(updatedProfiles)

        logger.log(.info, "Captured profile snapshot", metadata: [
            "profileID": profileID.uuidString,
            "profileName": name,
            "storageMode": captureResult.storageMode.rawValue
        ])

        return updatedProfiles
    }

    func addEmptyProfile(
        name: String,
        accountType: AccountType,
        notes: String?,
        supplementalSnapshotEnabled: Bool
    ) throws -> [CodexProfile] {
        let existing = try repository.loadProfiles()
        let id = UUID()
        let directory = try repository.createProfileDirectory(for: id)
        let profile = CodexProfile(
            id: id,
            name: name,
            accountType: accountType,
            notes: notes,
            profileDirectoryPath: directory.path,
            healthStatus: .incomplete,
            supplementalSnapshotEnabled: supplementalSnapshotEnabled
        )
        let updated = (existing + [profile]).sorted { $0.createdAt < $1.createdAt }
        try repository.saveProfiles(updated)
        return updated
    }

    func updateProfile(_ profile: CodexProfile) throws -> [CodexProfile] {
        var profiles = try repository.loadProfiles()
        guard let index = profiles.firstIndex(where: { $0.id == profile.id }) else {
            throw AppError.invalidProfile("档案不存在。")
        }
        var updatedProfile = profile
        updatedProfile.touch()
        profiles[index] = updatedProfile
        try repository.saveProfiles(profiles)
        return profiles
    }

    func renameProfile(id: UUID, to newName: String) throws -> [CodexProfile] {
        var profiles = try repository.loadProfiles()
        guard let index = profiles.firstIndex(where: { $0.id == id }) else {
            throw AppError.invalidProfile("档案不存在。")
        }
        profiles[index].name = newName
        profiles[index].touch()
        try repository.saveProfiles(profiles)
        return profiles
    }

    func deleteProfile(id: UUID) throws -> [CodexProfile] {
        var profiles = try repository.loadProfiles()
        guard let index = profiles.firstIndex(where: { $0.id == id }) else {
            throw AppError.invalidProfile("档案不存在。")
        }
        let profile = profiles.remove(at: index)
        try repository.deleteProfileDirectory(for: profile)
        try repository.saveProfiles(profiles)
        return profiles
    }

    func markActiveProfile(
        _ id: UUID?,
        requiresReauthentication: Bool = false,
        quotaSource: QuotaSnapshotSource = .switchRestore
    ) throws -> [CodexProfile] {
        var profiles = try repository.loadProfiles()
        for index in profiles.indices {
            profiles[index].isActive = profiles[index].id == id
            if profiles[index].id == id {
                profiles[index].lastSwitchedAt = Date()
                profiles[index].requiresReauthentication = requiresReauthentication
                profiles[index].healthStatus = requiresReauthentication ? .requiresReauth : .healthy
                if requiresReauthentication {
                    profiles[index].quotaStatus = .requiresReauth
                } else if quotaSource == .switchRestore {
                    profiles[index].quotaStatus = profiles[index].quotaSnapshot == nil ? .unavailable : .stale
                } else {
                    let environment = detector.detect()
                    profiles[index].applyDerivedState(quotaService.deriveState(from: environment.codexHomeURL, source: quotaSource))
                }
                profiles[index].touch()
            }
        }
        try repository.saveProfiles(profiles)
        return profiles
    }

    func validateProfiles() throws -> [CodexProfile] {
        let environment = detector.detect()
        var profiles = try repository.loadProfiles()

        for index in profiles.indices {
            let validation = try credentialStore.validate(profile: profiles[index], environment: environment)
            profiles[index].requiresReauthentication = validation.requiresReauthentication
            profiles[index].healthStatus = validation.isValid
                ? (validation.requiresReauthentication ? .requiresReauth : .healthy)
                : .corrupted
            if validation.requiresReauthentication {
                profiles[index].quotaStatus = .requiresReauth
            } else if profiles[index].quotaStatus == .requiresReauth {
                profiles[index].quotaStatus = profiles[index].quotaSnapshot == nil ? .unavailable : .stale
            }
            profiles[index].touch()
        }

        try repository.saveProfiles(profiles)
        return profiles
    }

    func refreshCurrentStateMetadata(
        for profileID: UUID,
        source: QuotaSnapshotSource = .liveRefresh
    ) throws -> [CodexProfile] {
        let environment = detector.detect()
        var profiles = try repository.loadProfiles()
        guard let index = profiles.firstIndex(where: { $0.id == profileID }) else {
            throw AppError.invalidProfile("档案不存在。")
        }

        let previous = profiles[index]
        profiles[index].applyDerivedState(quotaService.deriveState(from: environment.codexHomeURL, source: source))
        profiles[index].touch()

        if profiles[index] != previous {
            try repository.saveProfiles(profiles)
        }

        return profiles
    }

    func applyQuotaProbeResult(_ result: QuotaProbeResult, to profileID: UUID) throws -> [CodexProfile] {
        var profiles = try repository.loadProfiles()
        guard let index = profiles.firstIndex(where: { $0.id == profileID }) else {
            throw AppError.invalidProfile("档案不存在。")
        }

        profiles[index].applyDerivedState(result.derivedState)
        profiles[index].touch()
        try repository.saveProfiles(profiles)
        return profiles
    }

    func markQuotaState(
        for profileID: UUID,
        status: QuotaStatus,
        preserveSnapshot: Bool = true
    ) throws -> [CodexProfile] {
        var profiles = try repository.loadProfiles()
        guard let index = profiles.firstIndex(where: { $0.id == profileID }) else {
            throw AppError.invalidProfile("档案不存在。")
        }

        profiles[index].quotaStatus = status
        if !preserveSnapshot {
            profiles[index].quotaSnapshot = nil
        }
        profiles[index].touch()
        try repository.saveProfiles(profiles)
        return profiles
    }

    func lastRecoveryMessage() -> String? {
        guard let record = try? repository.loadActiveTransaction() else {
            return nil
        }
        return "上一次切换在「\(record.phase.displayMessage)」阶段未正常结束。请先查看日志，再进行下一次切换。"
    }
}
