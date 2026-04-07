import Foundation

struct CodexInstallation: Sendable {
    var appURL: URL?
    var bundleIdentifier: String
    var version: String?
    var codexHomeURL: URL
    var codexHomeExists: Bool
    var codexAppSupportURL: URL
    var codexAppSupportExists: Bool
    var authMode: String?
    var currentCredentialMode: CredentialStorageMode
    var issues: [String]

    var isInstalled: Bool {
        appURL != nil
    }
}

protocol CodexInstallationDetecting {
    func detect() -> CodexInstallation
}

final class CodexInstallationDetector: CodexInstallationDetecting {
    private let fileManager: FileManager
    private let paths: FileSystemPaths
    private let appCandidates: [URL]

    init(
        paths: FileSystemPaths,
        fileManager: FileManager = .default,
        appCandidates: [URL]? = nil
    ) {
        self.paths = paths
        self.fileManager = fileManager
        self.appCandidates = appCandidates ?? [
            URL(fileURLWithPath: "/Applications/Codex.app", isDirectory: true),
            fileManager.homeDirectoryForCurrentUser.appendingPathComponent("Applications/Codex.app", isDirectory: true)
        ]
    }

    func detect() -> CodexInstallation {
        let appURL = appCandidates.first(where: { fileManager.fileExists(atPath: $0.path) })
        let bundle = appURL.flatMap { Bundle(url: $0) }
        let authURL = paths.codexHomeDirectoryURL.appendingPathComponent("auth.json")

        var authMode: String?
        if let data = try? Data(contentsOf: authURL),
           let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
            authMode = json["auth_mode"] as? String
        }

        var issues: [String] = []
        if appURL == nil {
            issues.append("未在 /Applications 中找到 Codex.app。")
        }
        if !fileManager.fileExists(atPath: paths.codexHomeDirectoryURL.path) {
            issues.append("~/.codex 不存在。")
        }
        if !fileManager.fileExists(atPath: authURL.path) {
            issues.append("~/.codex/auth.json 不存在。")
        }

        return CodexInstallation(
            appURL: appURL,
            bundleIdentifier: bundle?.bundleIdentifier ?? "com.openai.codex",
            version: bundle?.infoDictionary?["CFBundleShortVersionString"] as? String,
            codexHomeURL: paths.codexHomeDirectoryURL,
            codexHomeExists: fileManager.fileExists(atPath: paths.codexHomeDirectoryURL.path),
            codexAppSupportURL: paths.codexAppSupportDirectoryURL,
            codexAppSupportExists: fileManager.fileExists(atPath: paths.codexAppSupportDirectoryURL.path),
            authMode: authMode,
            currentCredentialMode: fileManager.fileExists(atPath: authURL.path) ? .fileBacked : .keychainBacked,
            issues: issues
        )
    }
}
