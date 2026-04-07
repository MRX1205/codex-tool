import Foundation

struct AppEnvironment {
    let repository: ProfileRepositoryProtocol
    let profileManager: ProfileManager
    let switchService: SwitchTransactionCoordinating
    let detector: CodexInstallationDetecting
    let quotaService: QuotaService
    let quotaProbeRunner: QuotaProbeRunner
    let logger: SecureLogging
    let startupLauncher: StartupLaunching

    static func live() -> AppEnvironment {
        let paths = FileSystemPaths()
        let repository = ProfileRepository(paths: paths)
        let logger = SecureLogger(logFileURL: paths.logFileURL)
        let detector = CodexInstallationDetector(paths: paths)
        let quotaService = QuotaService()
        let fileStore = FileBackedCredentialStore(paths: paths)
        let keychainStore = KeychainCredentialStore()
        let credentialStore = CompositeCredentialStore(fileStore: fileStore, keychainStore: keychainStore)
        let processController = CodexProcessController()
        let quotaProbeRunner = QuotaProbeRunner(logger: logger, quotaService: quotaService)
        let profileManager = ProfileManager(
            repository: repository,
            credentialStore: credentialStore,
            detector: detector,
            quotaService: quotaService,
            logger: logger
        )
        let switchService = SwitchService(
            detector: detector,
            processController: processController,
            credentialStore: credentialStore,
            repository: repository,
            logger: logger
        )

        return AppEnvironment(
            repository: repository,
            profileManager: profileManager,
            switchService: switchService,
            detector: detector,
            quotaService: quotaService,
            quotaProbeRunner: quotaProbeRunner,
            logger: logger,
            startupLauncher: StartupLauncher()
        )
    }
}
