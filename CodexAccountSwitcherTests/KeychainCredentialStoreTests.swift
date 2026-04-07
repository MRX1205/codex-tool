import XCTest
@testable import CodexAccountSwitcher

final class KeychainCredentialStoreTests: XCTestCase {
    private final class MockKeychainClient: KeychainClient {
        var references: [KeychainReference]
        var missingReferenceIDs: Set<UUID>

        init(references: [KeychainReference], missingReferenceIDs: Set<UUID> = []) {
            self.references = references
            self.missingReferenceIDs = missingReferenceIDs
        }

        func locateCodexReferences() throws -> [KeychainReference] {
            references
        }

        func referenceExists(_ reference: KeychainReference) -> Bool {
            !missingReferenceIDs.contains(reference.id)
        }
    }

    func testCaptureReturnsReferencesWithoutSecretMaterial() throws {
        let reference = KeychainReference(itemKind: .genericPassword, service: "Codex", account: "user@example.com")
        let store = KeychainCredentialStore(keychainClient: MockKeychainClient(references: [reference]))
        let result = try store.captureCurrentState(
            into: FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true),
            environment: makeInstallation(paths: FileSystemPaths())
        )

        XCTAssertEqual(result.keychainReferences.count, 1)
        XCTAssertEqual(result.storageMode, .keychainBacked)
    }

    func testValidateFlagsMissingReferencesAsReauth() throws {
        let reference = KeychainReference(itemKind: .genericPassword, service: "Codex", account: "user@example.com")
        let store = KeychainCredentialStore(keychainClient: MockKeychainClient(references: [reference], missingReferenceIDs: [reference.id]))
        let profile = CodexProfile(
            name: "Business",
            accountType: .business,
            profileDirectoryPath: FileManager.default.temporaryDirectory.path,
            keychainReferences: [reference]
        )

        let result = try store.validate(profile: profile, environment: makeInstallation(paths: FileSystemPaths()))

        XCTAssertTrue(result.requiresReauthentication)
        XCTAssertEqual(result.warnings.count, 1)
    }
}
