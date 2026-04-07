import Foundation

struct FileSystemPaths: Sendable {
    let homeDirectoryURL: URL
    let appSupportDirectoryURL: URL
    let appRootDirectoryURL: URL
    let profilesRootDirectoryURL: URL
    let logsDirectoryURL: URL
    let diagnosticsDirectoryURL: URL
    let transactionsDirectoryURL: URL
    let codexHomeDirectoryURL: URL
    let codexSessionsDirectoryURL: URL
    let codexAppSupportDirectoryURL: URL
    let profilesMetadataURL: URL
    let activeTransactionURL: URL
    let lastTransactionURL: URL
    let logFileURL: URL

    init(fileManager: FileManager = .default, homeDirectoryURL: URL? = nil) {
        let home = homeDirectoryURL ?? fileManager.homeDirectoryForCurrentUser
        let appSupport = home
            .appendingPathComponent("Library", isDirectory: true)
            .appendingPathComponent("Application Support", isDirectory: true)
        let appRoot = appSupport.appendingPathComponent("CodexAccountSwitcher", isDirectory: true)
        let profilesRoot = appRoot.appendingPathComponent("profiles", isDirectory: true)
        let logs = appRoot.appendingPathComponent("logs", isDirectory: true)
        let diagnostics = appRoot.appendingPathComponent("diagnostics", isDirectory: true)
        let transactions = appRoot.appendingPathComponent("transactions", isDirectory: true)

        self.homeDirectoryURL = home
        self.appSupportDirectoryURL = appSupport
        self.appRootDirectoryURL = appRoot
        self.profilesRootDirectoryURL = profilesRoot
        self.logsDirectoryURL = logs
        self.diagnosticsDirectoryURL = diagnostics
        self.transactionsDirectoryURL = transactions
        self.codexHomeDirectoryURL = home.appendingPathComponent(".codex", isDirectory: true)
        self.codexSessionsDirectoryURL = self.codexHomeDirectoryURL.appendingPathComponent("sessions", isDirectory: true)
        self.codexAppSupportDirectoryURL = appSupport.appendingPathComponent("Codex", isDirectory: true)
        self.profilesMetadataURL = profilesRoot.appendingPathComponent("profiles.json")
        self.activeTransactionURL = diagnostics.appendingPathComponent("active-transaction.json")
        self.lastTransactionURL = diagnostics.appendingPathComponent("last-transaction.json")
        self.logFileURL = logs.appendingPathComponent("app.log")
    }

    func profileDirectory(for id: UUID) -> URL {
        profilesRootDirectoryURL.appendingPathComponent(id.uuidString, isDirectory: true)
    }
}
