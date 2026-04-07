import AppKit
import Foundation
import SwiftUI

@MainActor
final class AppViewModel: ObservableObject {
    @Published var profiles: [CodexProfile] = []
    @Published var installation: CodexInstallation?
    @Published var statusMessage: String = SwitchPhase.idle.displayMessage
    @Published var currentPhase: SwitchPhase = .idle
    @Published var activeEditorSheet: ProfileEditorSheet?
    @Published var errorMessage: String?
    @Published var warningMessages: [String] = []
    @Published var recoveryMessage: String?
    @Published var launchAtLoginEnabled: Bool = false
    @Published var isBusy: Bool = false
    @Published var probingProfileIDs: Set<UUID> = []

    private let environment: AppEnvironment
    private var hasLoaded = false

    init(environment: AppEnvironment) {
        self.environment = environment
    }

    var activeProfile: CodexProfile? {
        profiles.first(where: \.isActive)
    }

    var menuBarTitle: String {
        if let activeProfile {
            return "Codex：\(activeProfile.name)"
        }
        return "Codex：未配置"
    }

    var logFileURL: URL { environment.logger.logFileURL }
    var profileStorageRootURL: URL { environment.repository.paths.profilesRootDirectoryURL }

    var recommendedCaptureType: AccountType {
        if let activeProfile {
            return activeProfile.accountType
        }
        if !profiles.contains(where: { $0.accountType == .personal }) {
            return .personal
        }
        if !profiles.contains(where: { $0.accountType == .business }) {
            return .business
        }
        return .personal
    }

    func suggestedProfileName(for accountType: AccountType) -> String {
        let count = profiles.filter { $0.accountType == accountType }.count + 1
        switch accountType {
        case .personal:
            return "个人 \(count)"
        case .business:
            return "企业 \(count)"
        case .custom:
            return "自定义 \(count)"
        }
    }

    func loadIfNeeded() {
        guard !hasLoaded else { return }
        hasLoaded = true
        reloadAll()
    }

    func reloadAll() {
        installation = environment.detector.detect()
        launchAtLoginEnabled = environment.startupLauncher.isEnabled
        do {
            profiles = try environment.profileManager.validateProfiles()
            recoveryMessage = environment.profileManager.lastRecoveryMessage()
        } catch {
            do {
                profiles = try environment.profileManager.loadProfiles()
            } catch {
                errorMessage = readable(error)
            }
        }
    }

    func redetectCodex() {
        installation = environment.detector.detect()
        do {
            profiles = try environment.profileManager.validateProfiles()
            statusMessage = "已重新检测 Codex 安装状态"
        } catch {
            errorMessage = readable(error)
        }
    }

    func presentEditor(_ sheet: ProfileEditorSheet) {
        activeEditorSheet = sheet
    }

    func dismissEditor() {
        activeEditorSheet = nil
    }

    func activateApplication() {
        NSApp.activate(ignoringOtherApps: true)
    }

    func createEmptyProfile(from draft: ProfileEditorDraft) {
        mutate {
            profiles = try environment.profileManager.addEmptyProfile(
                name: draft.name,
                accountType: draft.accountType,
                notes: draft.notes.nilIfBlank,
                supplementalSnapshotEnabled: draft.supplementalSnapshotEnabled
            )
            statusMessage = "已创建档案 \(draft.name)"
            activeEditorSheet = nil
        }
    }

    func captureCurrentState(from draft: ProfileEditorDraft, existingProfileID: UUID? = nil) {
        mutate {
            profiles = try environment.profileManager.captureCurrentState(
                name: draft.name,
                accountType: draft.accountType,
                notes: draft.notes.nilIfBlank,
                supplementalSnapshotEnabled: draft.supplementalSnapshotEnabled,
                existingProfileID: existingProfileID
            )
            statusMessage = existingProfileID == nil
                ? "已将当前状态保存为 \(draft.name)"
                : "已更新 \(draft.name) 的快照"
            activeEditorSheet = nil
        }
    }

    func updateProfile(_ profile: CodexProfile, from draft: ProfileEditorDraft) {
        mutate {
            var updated = profile
            updated.name = draft.name
            updated.accountType = draft.accountType
            updated.notes = draft.notes.nilIfBlank
            updated.supplementalSnapshotEnabled = draft.supplementalSnapshotEnabled
            profiles = try environment.profileManager.updateProfile(updated)
            statusMessage = "已更新 \(draft.name)"
            activeEditorSheet = nil
        }
    }

    func renameProfile(_ profile: CodexProfile, to newName: String) {
        mutate {
            profiles = try environment.profileManager.renameProfile(id: profile.id, to: newName)
            statusMessage = "已将档案重命名为 \(newName)"
        }
    }

    func deleteProfile(_ profile: CodexProfile) {
        mutate {
            profiles = try environment.profileManager.deleteProfile(id: profile.id)
            statusMessage = "已删除档案 \(profile.name)"
        }
    }

    func toggleLaunchAtLogin() {
        do {
            try environment.startupLauncher.setEnabled(!launchAtLoginEnabled)
            launchAtLoginEnabled = environment.startupLauncher.isEnabled
        } catch {
            errorMessage = readable(error)
        }
    }

    func switchToProfile(_ profile: CodexProfile) async {
        guard !isBusy else { return }
        isBusy = true
        errorMessage = nil
        warningMessages = []

        do {
            let outcome = try await environment.switchService.switchProfile(
                to: profile,
                from: activeProfile
            ) { [weak self] phase, message in
                Task { @MainActor [weak self] in
                    self?.currentPhase = phase
                    self?.statusMessage = message
                }
            }

            profiles = try environment.profileManager.markActiveProfile(
                profile.id,
                requiresReauthentication: outcome.requiresReauthentication,
                quotaSource: .switchRestore
            )
            warningMessages = outcome.warnings

            if !outcome.requiresReauthentication,
               let activatedProfile = profiles.first(where: { $0.id == profile.id }) {
                do {
                    let probeResult = try await environment.quotaProbeRunner.probe(profile: activatedProfile)
                    profiles = try environment.profileManager.applyQuotaProbeResult(probeResult, to: activatedProfile.id)
                    warningMessages.append(contentsOf: probeResult.warnings)
                } catch {
                    let fallbackStatus: QuotaStatus = activatedProfile.quotaSnapshot == nil ? .unavailable : .stale
                    profiles = try environment.profileManager.markQuotaState(for: activatedProfile.id, status: fallbackStatus)
                    warningMessages.append("已切换到 \(profile.name)，但额度读取失败，暂时显示最近一次记录。")
                    loggerPrint("quota probe after switch failed: \(error.localizedDescription)")
                }
            }

            currentPhase = .completed
            statusMessage = SwitchPhase.completed.displayMessage
            recoveryMessage = nil
        } catch {
            currentPhase = .failed
            errorMessage = readable(error)
            statusMessage = readable(error)
        }

        isBusy = false
    }

    func refreshQuota(for profile: CodexProfile) async {
        guard !probingProfileIDs.contains(profile.id) else { return }

        probingProfileIDs.insert(profile.id)
        errorMessage = nil

        do {
            let probeResult = try await environment.quotaProbeRunner.probe(profile: profile)
            profiles = try environment.profileManager.applyQuotaProbeResult(probeResult, to: profile.id)
            if !probeResult.warnings.isEmpty {
                warningMessages = probeResult.warnings
            }
            statusMessage = profile.isActive
                ? "已刷新 \(profile.name) 的额度信息"
                : "已检测 \(profile.name) 的额度信息"
        } catch {
            do {
                let fallbackStatus: QuotaStatus = profile.quotaSnapshot == nil ? .unavailable : .stale
                profiles = try environment.profileManager.markQuotaState(for: profile.id, status: fallbackStatus)
            } catch {
                errorMessage = readable(error)
            }

            errorMessage = readable(error)
            statusMessage = readable(error)
        }

        probingProfileIDs.remove(profile.id)
    }

    func openProfileStorage() {
        NSWorkspace.shared.open(profileStorageRootURL)
    }

    func openDirectory(for profile: CodexProfile) {
        NSWorkspace.shared.open(profile.profileDirectoryURL)
    }

    func openLogs() {
        NSWorkspace.shared.open(logFileURL)
    }

    func recentLogs(limit: Int = 50) -> [String] {
        environment.logger.recentEntries(limit: limit)
    }

    private func mutate(_ body: () throws -> Void) {
        errorMessage = nil
        do {
            try body()
        } catch {
            errorMessage = readable(error)
        }
    }

    private func loggerPrint(_ message: String) {
        environment.logger.log(.warning, message, metadata: [:])
    }

    private func readable(_ error: Error) -> String {
        (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
    }
}

private extension String {
    var nilIfBlank: String? {
        trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : self
    }
}
