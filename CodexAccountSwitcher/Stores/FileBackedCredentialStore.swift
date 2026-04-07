import CryptoKit
import Foundation

final class FileBackedCredentialStore: CredentialStore {
    struct ManagedItem: Sendable {
        var relativePath: String
        var required: Bool
        var kind: CapturedArtifactKind
    }

    static let defaultManagedItems: [ManagedItem] = [
        ManagedItem(relativePath: "auth.json", required: true, kind: .sensitiveCredentialFile),
        ManagedItem(relativePath: "config.toml", required: true, kind: .configurationFile),
        ManagedItem(relativePath: ".codex-global-state.json", required: false, kind: .configurationFile)
    ]

    private let fileManager: FileManager
    private let paths: FileSystemPaths
    private let atomicCoordinator: AtomicFileCoordinating
    private let managedItems: [ManagedItem]

    init(
        paths: FileSystemPaths,
        fileManager: FileManager = .default,
        atomicCoordinator: AtomicFileCoordinating = AtomicFileCoordinator(),
        managedItems: [ManagedItem] = FileBackedCredentialStore.defaultManagedItems
    ) {
        self.paths = paths
        self.fileManager = fileManager
        self.atomicCoordinator = atomicCoordinator
        self.managedItems = managedItems
    }

    func captureCurrentState(into profileDirectory: URL, environment: CodexInstallation) throws -> CredentialCaptureResult {
        guard fileManager.fileExists(atPath: paths.codexHomeDirectoryURL.path) else {
            throw AppError.codexHomeMissing(paths.codexHomeDirectoryURL)
        }

        let snapshotDirectory = profileDirectory.appendingPathComponent("snapshots/codex-home", isDirectory: true)
        try atomicCoordinator.resetDirectory(snapshotDirectory)

        var artifacts: [CapturedArtifact] = []

        for item in managedItems {
            let sourceURL = paths.codexHomeDirectoryURL.appendingPathComponent(item.relativePath)
            let destinationURL = snapshotDirectory.appendingPathComponent(item.relativePath)

            if fileManager.fileExists(atPath: sourceURL.path) {
                try fileManager.createDirectory(at: destinationURL.deletingLastPathComponent(), withIntermediateDirectories: true)
                try fileManager.copyItem(at: sourceURL, to: destinationURL)

                let attributes = try fileManager.attributesOfItem(atPath: sourceURL.path)
                let fileSize = (attributes[.size] as? NSNumber)?.int64Value ?? 0
                let digest = try Self.sha256(for: sourceURL, fileManager: fileManager)

                artifacts.append(
                    CapturedArtifact(
                        relativePath: item.relativePath,
                        kind: item.kind,
                        required: item.required,
                        byteCount: fileSize,
                        sha256: digest
                    )
                )
            } else if item.required {
                throw AppError.requiredFileMissing(item.relativePath)
            }
        }

        return CredentialCaptureResult(
            capturedArtifacts: artifacts,
            keychainReferences: [],
            storageMode: .fileBacked,
            warnings: []
        )
    }

    func validate(profile: CodexProfile, environment: CodexInstallation) throws -> ProfileValidationResult {
        let snapshotDirectory = profile.snapshotDirectoryURL
        var warnings: [String] = []

        for item in managedItems where item.required {
            let fileURL = snapshotDirectory.appendingPathComponent(item.relativePath)
            if !fileManager.fileExists(atPath: fileURL.path) {
                warnings.append("缺少必需的快照文件：\(item.relativePath)")
            }
        }

        return ProfileValidationResult(
            isValid: warnings.isEmpty,
            warnings: warnings,
            requiresReauthentication: false
        )
    }

    func backupCurrentState(to checkpointDirectory: URL, environment: CodexInstallation) throws -> CredentialCheckpoint {
        let backupDirectory = checkpointDirectory.appendingPathComponent("file-backup", isDirectory: true)
        try atomicCoordinator.resetDirectory(backupDirectory)

        for item in managedItems {
            let sourceURL = paths.codexHomeDirectoryURL.appendingPathComponent(item.relativePath)
            let destinationURL = backupDirectory.appendingPathComponent(item.relativePath)

            if fileManager.fileExists(atPath: sourceURL.path) {
                try fileManager.createDirectory(at: destinationURL.deletingLastPathComponent(), withIntermediateDirectories: true)
                try fileManager.copyItem(at: sourceURL, to: destinationURL)
            }
        }

        return CredentialCheckpoint(
            rootDirectoryPath: checkpointDirectory.path,
            fileBackupDirectoryPath: backupDirectory.path
        )
    }

    func restore(profile: CodexProfile, checkpoint: CredentialCheckpoint?, environment: CodexInstallation) throws -> CredentialRestoreResult {
        let validation = try validate(profile: profile, environment: environment)
        guard validation.isValid else {
            throw AppError.invalidProfile(validation.warnings.joined(separator: "\n"))
        }

        let relativePaths = managedItems.map(\.relativePath)
        try atomicCoordinator.replaceManagedFiles(
            relativePaths: relativePaths,
            from: profile.snapshotDirectoryURL,
            to: paths.codexHomeDirectoryURL
        )

        return CredentialRestoreResult(
            warnings: [],
            requiresReauthentication: false
        )
    }

    func rollback(using checkpoint: CredentialCheckpoint, environment: CodexInstallation) throws {
        guard let backupURL = checkpoint.fileBackupDirectoryURL else {
            return
        }

        let relativePaths = managedItems.map(\.relativePath)
        try atomicCoordinator.replaceManagedFiles(
            relativePaths: relativePaths,
            from: backupURL,
            to: paths.codexHomeDirectoryURL
        )
    }

    private static func sha256(for url: URL, fileManager: FileManager) throws -> String {
        let data = try Data(contentsOf: url)
        let digest = SHA256.hash(data: data)
        return digest.map { String(format: "%02x", $0) }.joined()
    }
}
