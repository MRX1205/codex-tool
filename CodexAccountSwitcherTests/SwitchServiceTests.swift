import XCTest
@testable import CodexAccountSwitcher

final class SwitchServiceTests: XCTestCase {
    private final class PhaseRecorder: @unchecked Sendable {
        private let lock = NSLock()
        private(set) var phases: [SwitchPhase] = []

        func append(_ phase: SwitchPhase) {
            lock.lock()
            phases.append(phase)
            lock.unlock()
        }
    }

    func testSuccessfulSwitchRunsExpectedPhases() async throws {
        let temporaryDirectory = try TemporaryDirectory()
        let paths = FileSystemPaths(homeDirectoryURL: temporaryDirectory.url)
        let repository = ProfileRepository(paths: paths)
        let logger = MemoryLogger()
        let detector = StaticDetector(installation: makeInstallation(paths: paths))
        let processController = MockProcessController()
        let credentialStore = MockCredentialStore()
        let service = SwitchService(
            detector: detector,
            processController: processController,
            credentialStore: credentialStore,
            repository: repository,
            logger: logger
        )
        let profile = CodexProfile(name: "Business", accountType: .business, profileDirectoryPath: paths.profileDirectory(for: UUID()).path)

        let recorder = PhaseRecorder()
        let outcome = try await service.switchProfile(to: profile, from: nil) { phase, _ in
            recorder.append(phase)
        }

        XCTAssertEqual(recorder.phases, [.validatingEnvironment, .closingCodex, .snapshottingCurrent, .preparingRestore, .restoringFiles, .verifyingRestoredState, .relaunchingCodex, .completed])
        XCTAssertTrue(processController.terminated)
        XCTAssertTrue(processController.relaunched)
        XCTAssertTrue(credentialStore.backupCalled)
        XCTAssertFalse(outcome.requiresReauthentication)
    }

    func testSwitchBubblesTerminateTimeout() async throws {
        let temporaryDirectory = try TemporaryDirectory()
        let paths = FileSystemPaths(homeDirectoryURL: temporaryDirectory.url)
        let repository = ProfileRepository(paths: paths)
        let logger = MemoryLogger()
        let detector = StaticDetector(installation: makeInstallation(paths: paths))
        let processController = MockProcessController()
        processController.terminateError = AppError.processTerminationTimedOut
        let credentialStore = MockCredentialStore()
        let service = SwitchService(
            detector: detector,
            processController: processController,
            credentialStore: credentialStore,
            repository: repository,
            logger: logger
        )
        let profile = CodexProfile(name: "Business", accountType: .business, profileDirectoryPath: paths.profileDirectory(for: UUID()).path)

        do {
            _ = try await service.switchProfile(to: profile, from: nil) { _, _ in }
            XCTFail("Expected switch to throw")
        } catch {
            guard case AppError.processTerminationTimedOut = error else {
                return XCTFail("Unexpected error \(error)")
            }
            XCTAssertFalse(credentialStore.backupCalled)
        }
    }

    func testRestoreFailureTriggersRollback() async throws {
        let temporaryDirectory = try TemporaryDirectory()
        let paths = FileSystemPaths(homeDirectoryURL: temporaryDirectory.url)
        let repository = ProfileRepository(paths: paths)
        let logger = MemoryLogger()
        let detector = StaticDetector(installation: makeInstallation(paths: paths))
        let processController = MockProcessController()
        let credentialStore = MockCredentialStore()
        credentialStore.restoreError = AppError.restoreFailed("boom")
        let service = SwitchService(
            detector: detector,
            processController: processController,
            credentialStore: credentialStore,
            repository: repository,
            logger: logger
        )
        let profile = CodexProfile(name: "Business", accountType: .business, profileDirectoryPath: paths.profileDirectory(for: UUID()).path)

        do {
            _ = try await service.switchProfile(to: profile, from: nil) { _, _ in }
            XCTFail("Expected switch to throw")
        } catch {
            XCTAssertTrue(credentialStore.rollbackCalled)
        }
    }
}
