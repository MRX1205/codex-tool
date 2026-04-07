import Foundation

enum ProfileHealthStatus: String, Codable, CaseIterable, Sendable {
    case healthy
    case incomplete
    case requiresReauth
    case corrupted

    var title: String {
        switch self {
        case .healthy:
            "正常"
        case .incomplete:
            "不完整"
        case .requiresReauth:
            "需要重新登录"
        case .corrupted:
            "已损坏"
        }
    }
}

struct CodexProfile: Identifiable, Codable, Hashable, Sendable {
    var id: UUID
    var name: String
    var accountType: AccountType
    var notes: String?
    var profileDirectoryPath: String
    var credentialStorageMode: CredentialStorageMode
    var lastSwitchedAt: Date?
    var isActive: Bool
    var healthStatus: ProfileHealthStatus
    var supplementalSnapshotEnabled: Bool
    var keychainReferences: [KeychainReference]
    var capturedArtifacts: [CapturedArtifact]
    var identitySummary: String?
    var maskedAccountID: String?
    var quotaSnapshot: QuotaSnapshot?
    var quotaStatus: QuotaStatus
    var quotaLastCheckedAt: Date?
    var quotaLastSource: QuotaSnapshotSource?
    var requiresReauthentication: Bool
    var createdAt: Date
    var updatedAt: Date

    private enum CodingKeys: String, CodingKey {
        case id
        case name
        case accountType
        case notes
        case profileDirectoryPath
        case credentialStorageMode
        case lastSwitchedAt
        case isActive
        case healthStatus
        case supplementalSnapshotEnabled
        case keychainReferences
        case capturedArtifacts
        case identitySummary
        case maskedAccountID
        case quotaSnapshot
        case quotaStatus
        case quotaLastCheckedAt
        case quotaLastSource
        case requiresReauthentication
        case createdAt
        case updatedAt
    }

    init(
        id: UUID = UUID(),
        name: String,
        accountType: AccountType,
        notes: String? = nil,
        profileDirectoryPath: String,
        credentialStorageMode: CredentialStorageMode = .fileBacked,
        lastSwitchedAt: Date? = nil,
        isActive: Bool = false,
        healthStatus: ProfileHealthStatus = .incomplete,
        supplementalSnapshotEnabled: Bool = false,
        keychainReferences: [KeychainReference] = [],
        capturedArtifacts: [CapturedArtifact] = [],
        identitySummary: String? = nil,
        maskedAccountID: String? = nil,
        quotaSnapshot: QuotaSnapshot? = nil,
        quotaStatus: QuotaStatus = .unavailable,
        quotaLastCheckedAt: Date? = nil,
        quotaLastSource: QuotaSnapshotSource? = nil,
        requiresReauthentication: Bool = false,
        createdAt: Date = Date(),
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.name = name
        self.accountType = accountType
        self.notes = notes
        self.profileDirectoryPath = profileDirectoryPath
        self.credentialStorageMode = credentialStorageMode
        self.lastSwitchedAt = lastSwitchedAt
        self.isActive = isActive
        self.healthStatus = healthStatus
        self.supplementalSnapshotEnabled = supplementalSnapshotEnabled
        self.keychainReferences = keychainReferences
        self.capturedArtifacts = capturedArtifacts
        self.identitySummary = identitySummary
        self.maskedAccountID = maskedAccountID
        self.quotaSnapshot = quotaSnapshot
        self.quotaStatus = quotaStatus
        self.quotaLastCheckedAt = quotaLastCheckedAt
        self.quotaLastSource = quotaLastSource
        self.requiresReauthentication = requiresReauthentication
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)

        id = try container.decode(UUID.self, forKey: .id)
        name = try container.decode(String.self, forKey: .name)
        accountType = try container.decode(AccountType.self, forKey: .accountType)
        notes = try container.decodeIfPresent(String.self, forKey: .notes)
        profileDirectoryPath = try container.decode(String.self, forKey: .profileDirectoryPath)
        credentialStorageMode = try container.decodeIfPresent(CredentialStorageMode.self, forKey: .credentialStorageMode) ?? .fileBacked
        lastSwitchedAt = try container.decodeIfPresent(Date.self, forKey: .lastSwitchedAt)
        isActive = try container.decodeIfPresent(Bool.self, forKey: .isActive) ?? false
        healthStatus = try container.decodeIfPresent(ProfileHealthStatus.self, forKey: .healthStatus) ?? .incomplete
        supplementalSnapshotEnabled = try container.decodeIfPresent(Bool.self, forKey: .supplementalSnapshotEnabled) ?? false
        keychainReferences = try container.decodeIfPresent([KeychainReference].self, forKey: .keychainReferences) ?? []
        capturedArtifacts = try container.decodeIfPresent([CapturedArtifact].self, forKey: .capturedArtifacts) ?? []
        identitySummary = try container.decodeIfPresent(String.self, forKey: .identitySummary)
        maskedAccountID = try container.decodeIfPresent(String.self, forKey: .maskedAccountID)
        quotaSnapshot = try container.decodeIfPresent(QuotaSnapshot.self, forKey: .quotaSnapshot)
        quotaStatus = try container.decodeIfPresent(QuotaStatus.self, forKey: .quotaStatus)
            ?? (quotaSnapshot == nil ? .unavailable : .stale)
        quotaLastCheckedAt = try container.decodeIfPresent(Date.self, forKey: .quotaLastCheckedAt)
        quotaLastSource = try container.decodeIfPresent(QuotaSnapshotSource.self, forKey: .quotaLastSource)
        requiresReauthentication = try container.decodeIfPresent(Bool.self, forKey: .requiresReauthentication) ?? false
        createdAt = try container.decodeIfPresent(Date.self, forKey: .createdAt) ?? Date()
        updatedAt = try container.decodeIfPresent(Date.self, forKey: .updatedAt) ?? createdAt
    }

    var profileDirectoryURL: URL {
        URL(fileURLWithPath: profileDirectoryPath, isDirectory: true)
    }

    var metadataDirectoryURL: URL {
        profileDirectoryURL.appendingPathComponent("metadata", isDirectory: true)
    }

    var snapshotDirectoryURL: URL {
        profileDirectoryURL.appendingPathComponent("snapshots/codex-home", isDirectory: true)
    }

    var supplementalDirectoryURL: URL {
        profileDirectoryURL.appendingPathComponent("supplemental", isDirectory: true)
    }

    var backupsDirectoryURL: URL {
        profileDirectoryURL.appendingPathComponent("backups", isDirectory: true)
    }

    var diagnosticsDirectoryURL: URL {
        profileDirectoryURL.appendingPathComponent("diagnostics", isDirectory: true)
    }

    var displaySubtitle: String {
        var items: [String] = [accountType.title, credentialStorageMode.title]
        if let lastSwitchedAt {
            items.append("上次切换 \(lastSwitchedAt.formatted(date: .abbreviated, time: .shortened))")
        }
        return items.joined(separator: " · ")
    }

    var effectiveQuotaStatus: QuotaStatus {
        if requiresReauthentication {
            return .requiresReauth
        }
        return quotaStatus
    }

    var identityLine: String? {
        let rawParts: [String?] = [identitySummary, maskedAccountID]
        let parts = rawParts.compactMap { $0 }.filter { !$0.isEmpty }
        guard !parts.isEmpty else { return nil }
        return parts.joined(separator: " · ")
    }

    var quotaSummaryLine: String? {
        guard let quotaSnapshot else { return nil }

        var parts: [String] = [quotaSnapshot.planDisplayTitle]
        if let primaryWindow = quotaSnapshot.primaryWindow {
            parts.append("\(primaryWindow.shortWindowTitle)剩余 \(Int(primaryWindow.remainingPercent.rounded()))%")
        }
        if let secondaryWindow = quotaSnapshot.secondaryWindow {
            parts.append("\(secondaryWindow.shortWindowTitle)剩余 \(Int(secondaryWindow.remainingPercent.rounded()))%")
        }
        return parts.joined(separator: " · ")
    }

    var quotaResetSummaryLine: String? {
        guard let quotaSnapshot else { return nil }

        var parts: [String] = []
        if let primaryWindow = quotaSnapshot.primaryWindow {
            parts.append("5 小时：\(primaryWindow.resetDescription())")
        }
        if let secondaryWindow = quotaSnapshot.secondaryWindow {
            parts.append("周：\(secondaryWindow.resetDescription())")
        }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }

    var quotaFreshnessLine: String {
        switch effectiveQuotaStatus {
        case .fresh:
            if let quotaLastCheckedAt {
                return "最近更新：\(DateFormatting.relativeString(for: quotaLastCheckedAt))"
            }
            return "额度信息已更新"
        case .stale:
            if let quotaLastCheckedAt {
                return "最近一次记录：\(DateFormatting.relativeString(for: quotaLastCheckedAt))"
            }
            return "显示最近一次记录"
        case .unavailable:
            return "尚未获取到额度信息"
        case .requiresReauth:
            return "需要重新登录后才能读取额度"
        case .probing:
            return "正在检测额度"
        }
    }

    mutating func touch() {
        updatedAt = Date()
    }

    mutating func applyDerivedState(_ state: QuotaDerivedState, preserveExistingSnapshot: Bool = true) {
        if let identitySummary = state.identitySummary {
            self.identitySummary = identitySummary
        }
        if let maskedAccountID = state.maskedAccountID {
            self.maskedAccountID = maskedAccountID
        }
        if let quotaSnapshot = state.quotaSnapshot {
            self.quotaSnapshot = quotaSnapshot
        } else if !preserveExistingSnapshot {
            self.quotaSnapshot = nil
        }

        quotaStatus = requiresReauthentication ? .requiresReauth : state.quotaStatus

        if let quotaLastCheckedAt = state.quotaLastCheckedAt {
            self.quotaLastCheckedAt = quotaLastCheckedAt
        }
        if let quotaLastSource = state.quotaLastSource {
            self.quotaLastSource = quotaLastSource
        }
    }
}
