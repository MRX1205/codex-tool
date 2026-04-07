import Foundation

protocol ProfileRepositoryProtocol {
    var paths: FileSystemPaths { get }
    func ensureBaseDirectories() throws
    func loadProfiles() throws -> [CodexProfile]
    func saveProfiles(_ profiles: [CodexProfile]) throws
    func createProfileDirectory(for id: UUID) throws -> URL
    func deleteProfileDirectory(for profile: CodexProfile) throws
    func saveActiveTransaction(_ record: SwitchTransactionRecord) throws
    func loadActiveTransaction() throws -> SwitchTransactionRecord?
    func clearActiveTransaction() throws
    func saveLastTransaction(_ record: SwitchTransactionRecord) throws
    func loadLastTransaction() throws -> SwitchTransactionRecord?
}

final class ProfileRepository: ProfileRepositoryProtocol {
    struct ProfileIndex: Codable {
        var profiles: [CodexProfile]
    }

    let paths: FileSystemPaths
    private let fileManager: FileManager
    private let encoder: JSONEncoder
    private let decoder: JSONDecoder

    init(paths: FileSystemPaths, fileManager: FileManager = .default) {
        self.paths = paths
        self.fileManager = fileManager
        self.encoder = JSONEncoder()
        self.encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        self.encoder.dateEncodingStrategy = .iso8601
        self.decoder = JSONDecoder()
        self.decoder.dateDecodingStrategy = .iso8601
    }

    func ensureBaseDirectories() throws {
        try fileManager.createDirectory(at: paths.appRootDirectoryURL, withIntermediateDirectories: true)
        try fileManager.createDirectory(at: paths.profilesRootDirectoryURL, withIntermediateDirectories: true)
        try fileManager.createDirectory(at: paths.logsDirectoryURL, withIntermediateDirectories: true)
        try fileManager.createDirectory(at: paths.diagnosticsDirectoryURL, withIntermediateDirectories: true)
        try fileManager.createDirectory(at: paths.transactionsDirectoryURL, withIntermediateDirectories: true)
    }

    func loadProfiles() throws -> [CodexProfile] {
        try ensureBaseDirectories()

        guard fileManager.fileExists(atPath: paths.profilesMetadataURL.path) else {
            return []
        }

        let data = try Data(contentsOf: paths.profilesMetadataURL)
        let index: ProfileIndex

        do {
            index = try decoder.decode(ProfileIndex.self, from: data)
        } catch {
            throw AppError.repositoryFailure("档案元数据无法读取，可能是旧版本数据未迁移完整或文件已损坏。请先备份并查看日志。")
        }

        return index.profiles.sorted { $0.createdAt < $1.createdAt }
    }

    func saveProfiles(_ profiles: [CodexProfile]) throws {
        try ensureBaseDirectories()
        let data = try encoder.encode(ProfileIndex(profiles: profiles))
        try data.write(to: paths.profilesMetadataURL, options: .atomic)
    }

    func createProfileDirectory(for id: UUID) throws -> URL {
        try ensureBaseDirectories()
        let directory = paths.profileDirectory(for: id)
        try fileManager.createDirectory(at: directory, withIntermediateDirectories: true)
        try fileManager.createDirectory(at: directory.appendingPathComponent("metadata", isDirectory: true), withIntermediateDirectories: true)
        try fileManager.createDirectory(at: directory.appendingPathComponent("snapshots/codex-home", isDirectory: true), withIntermediateDirectories: true)
        try fileManager.createDirectory(at: directory.appendingPathComponent("supplemental", isDirectory: true), withIntermediateDirectories: true)
        try fileManager.createDirectory(at: directory.appendingPathComponent("backups", isDirectory: true), withIntermediateDirectories: true)
        try fileManager.createDirectory(at: directory.appendingPathComponent("diagnostics", isDirectory: true), withIntermediateDirectories: true)
        return directory
    }

    func deleteProfileDirectory(for profile: CodexProfile) throws {
        if fileManager.fileExists(atPath: profile.profileDirectoryURL.path) {
            try fileManager.removeItem(at: profile.profileDirectoryURL)
        }
    }

    func saveActiveTransaction(_ record: SwitchTransactionRecord) throws {
        try ensureBaseDirectories()
        let data = try encoder.encode(record)
        try data.write(to: paths.activeTransactionURL, options: .atomic)
    }

    func loadActiveTransaction() throws -> SwitchTransactionRecord? {
        guard fileManager.fileExists(atPath: paths.activeTransactionURL.path) else {
            return nil
        }
        let data = try Data(contentsOf: paths.activeTransactionURL)
        return try decoder.decode(SwitchTransactionRecord.self, from: data)
    }

    func clearActiveTransaction() throws {
        if fileManager.fileExists(atPath: paths.activeTransactionURL.path) {
            try fileManager.removeItem(at: paths.activeTransactionURL)
        }
    }

    func saveLastTransaction(_ record: SwitchTransactionRecord) throws {
        try ensureBaseDirectories()
        let data = try encoder.encode(record)
        try data.write(to: paths.lastTransactionURL, options: .atomic)
    }

    func loadLastTransaction() throws -> SwitchTransactionRecord? {
        guard fileManager.fileExists(atPath: paths.lastTransactionURL.path) else {
            return nil
        }
        let data = try Data(contentsOf: paths.lastTransactionURL)
        return try decoder.decode(SwitchTransactionRecord.self, from: data)
    }
}
