import XCTest
@testable import CodexAccountSwitcher

final class ProfileRepositoryTests: XCTestCase {
    func testSaveAndLoadProfilesRoundTrip() throws {
        let temporaryDirectory = try TemporaryDirectory()
        let paths = FileSystemPaths(homeDirectoryURL: temporaryDirectory.url)
        let repository = ProfileRepository(paths: paths)
        let firstDirectory = try repository.createProfileDirectory(for: UUID())
        let secondDirectory = try repository.createProfileDirectory(for: UUID())

        let profiles = [
            CodexProfile(name: "Personal", accountType: .personal, profileDirectoryPath: firstDirectory.path, isActive: true),
            CodexProfile(name: "Business", accountType: .business, profileDirectoryPath: secondDirectory.path)
        ]

        try repository.saveProfiles(profiles)
        let loaded = try repository.loadProfiles()

        XCTAssertEqual(loaded.count, 2)
        XCTAssertEqual(loaded.first?.name, "Personal")
        XCTAssertTrue(loaded.contains(where: { $0.name == "Business" }))
    }

    func testDeleteProfileDirectoryRemovesStoredSnapshot() throws {
        let temporaryDirectory = try TemporaryDirectory()
        let paths = FileSystemPaths(homeDirectoryURL: temporaryDirectory.url)
        let repository = ProfileRepository(paths: paths)
        let directory = try repository.createProfileDirectory(for: UUID())
        let profile = CodexProfile(name: "Personal", accountType: .personal, profileDirectoryPath: directory.path)

        XCTAssertTrue(FileManager.default.fileExists(atPath: directory.path))
        try repository.deleteProfileDirectory(for: profile)
        XCTAssertFalse(FileManager.default.fileExists(atPath: directory.path))
    }

    func testMarkActiveProfileKeepsSingleActiveProfile() throws {
        let temporaryDirectory = try TemporaryDirectory()
        let paths = FileSystemPaths(homeDirectoryURL: temporaryDirectory.url)
        let repository = ProfileRepository(paths: paths)
        let logger = MemoryLogger()
        let store = MockCredentialStore()
        let detector = StaticDetector(installation: makeInstallation(paths: paths))
        let manager = ProfileManager(
            repository: repository,
            credentialStore: store,
            detector: detector,
            quotaService: QuotaService(),
            logger: logger
        )

        let firstDirectory = try repository.createProfileDirectory(for: UUID())
        let secondDirectory = try repository.createProfileDirectory(for: UUID())
        try repository.saveProfiles([
            CodexProfile(name: "Personal", accountType: .personal, profileDirectoryPath: firstDirectory.path, isActive: true),
            CodexProfile(name: "Business", accountType: .business, profileDirectoryPath: secondDirectory.path)
        ])

        let profiles = try manager.loadProfiles()
        let business = try XCTUnwrap(profiles.first(where: { $0.name == "Business" }))
        let updated = try manager.markActiveProfile(business.id)

        XCTAssertEqual(updated.filter(\.isActive).count, 1)
        XCTAssertEqual(updated.first(where: \.isActive)?.name, "Business")
    }

    func testProfilesSupportMultiplePersonalAndBusinessAccounts() throws {
        let temporaryDirectory = try TemporaryDirectory()
        let paths = FileSystemPaths(homeDirectoryURL: temporaryDirectory.url)
        let repository = ProfileRepository(paths: paths)

        let personalOne = try repository.createProfileDirectory(for: UUID())
        let personalTwo = try repository.createProfileDirectory(for: UUID())
        let businessOne = try repository.createProfileDirectory(for: UUID())
        let businessTwo = try repository.createProfileDirectory(for: UUID())

        try repository.saveProfiles([
            CodexProfile(name: "个人 1", accountType: .personal, profileDirectoryPath: personalOne.path),
            CodexProfile(name: "个人 2", accountType: .personal, profileDirectoryPath: personalTwo.path),
            CodexProfile(name: "企业 1", accountType: .business, profileDirectoryPath: businessOne.path),
            CodexProfile(name: "企业 2", accountType: .business, profileDirectoryPath: businessTwo.path)
        ])

        let loaded = try repository.loadProfiles()
        XCTAssertEqual(loaded.filter { $0.accountType == .personal }.count, 2)
        XCTAssertEqual(loaded.filter { $0.accountType == .business }.count, 2)
    }

    func testLoadProfilesSupportsLegacyMetadataWithoutQuotaFields() throws {
        let temporaryDirectory = try TemporaryDirectory()
        let paths = FileSystemPaths(homeDirectoryURL: temporaryDirectory.url)
        let repository = ProfileRepository(paths: paths)
        try repository.ensureBaseDirectories()

        let legacyJSON = #"""
        {
          "profiles" : [
            {
              "accountType" : "personal",
              "capturedArtifacts" : [],
              "createdAt" : "2026-04-05T17:27:31Z",
              "credentialStorageMode" : "fileBacked",
              "healthStatus" : "healthy",
              "id" : "1D893CB0-6929-42B4-BDFF-9444E563B063",
              "isActive" : true,
              "keychainReferences" : [],
              "lastSwitchedAt" : "2026-04-05T17:42:07Z",
              "name" : "主号",
              "notes" : "主号",
              "profileDirectoryPath" : "/tmp/profile-1",
              "requiresReauthentication" : false,
              "supplementalSnapshotEnabled" : false,
              "updatedAt" : "2026-04-05T17:45:20Z"
            }
          ]
        }
        """#

        try Data(legacyJSON.utf8).write(to: paths.profilesMetadataURL, options: .atomic)

        let loaded = try repository.loadProfiles()
        XCTAssertEqual(loaded.count, 1)
        XCTAssertEqual(loaded.first?.name, "主号")
        XCTAssertEqual(loaded.first?.quotaStatus, .unavailable)
        XCTAssertNil(loaded.first?.quotaSnapshot)
    }

    func testMarkActiveProfilePreservesStoredQuotaOnSwitchRestore() throws {
        let temporaryDirectory = try TemporaryDirectory()
        let paths = FileSystemPaths(homeDirectoryURL: temporaryDirectory.url)
        let repository = ProfileRepository(paths: paths)
        let logger = MemoryLogger()
        let store = MockCredentialStore()
        let detector = StaticDetector(installation: makeInstallation(paths: paths))
        let manager = ProfileManager(
            repository: repository,
            credentialStore: store,
            detector: detector,
            quotaService: QuotaService(),
            logger: logger
        )

        let sessionsDirectory = paths.codexSessionsDirectoryURL.appendingPathComponent("2026/04/07", isDirectory: true)
        try FileManager.default.createDirectory(at: sessionsDirectory, withIntermediateDirectories: true)
        let sessionFile = sessionsDirectory.appendingPathComponent("latest.jsonl")
        let sessionLine = #"{"timestamp":"2026-04-07T03:14:00Z","type":"event_msg","payload":{"type":"token_count","rate_limits":{"primary":{"used_percent":21.0,"window_minutes":300,"resets_at":1775518800},"secondary":{"used_percent":17.0,"window_minutes":10080,"resets_at":1776037200},"plan_type":"plus"}}}"#
        try Data(sessionLine.utf8).write(to: sessionFile)

        let personalDirectory = try repository.createProfileDirectory(for: UUID())
        let businessDirectory = try repository.createProfileDirectory(for: UUID())
        let preservedSnapshot = QuotaSnapshot(
            planType: "team",
            credits: nil,
            primaryWindow: QuotaWindow(windowMinutes: 300, usedPercent: 3, resetsAt: Date(timeIntervalSince1970: 1_775_518_800)),
            secondaryWindow: QuotaWindow(windowMinutes: 10_080, usedPercent: 29, resetsAt: Date(timeIntervalSince1970: 1_776_037_200)),
            capturedAt: Date(timeIntervalSince1970: 1_775_517_640)
        )

        try repository.saveProfiles([
            CodexProfile(name: "个人 1", accountType: .personal, profileDirectoryPath: personalDirectory.path, isActive: true),
            CodexProfile(
                name: "企业 1",
                accountType: .business,
                profileDirectoryPath: businessDirectory.path,
                quotaSnapshot: preservedSnapshot,
                quotaStatus: .fresh
            )
        ])

        let profiles = try manager.loadProfiles()
        let business = try XCTUnwrap(profiles.first(where: { $0.name == "企业 1" }))
        let updated = try manager.markActiveProfile(business.id, quotaSource: .switchRestore)

        let activated = try XCTUnwrap(updated.first(where: { $0.id == business.id }))
        XCTAssertEqual(activated.quotaSnapshot?.planType, "team")
        XCTAssertEqual(activated.quotaSnapshot?.primaryWindow?.usedPercent, 3)
        XCTAssertEqual(activated.quotaStatus, .stale)
    }
}
