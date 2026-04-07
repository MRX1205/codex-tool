import Foundation
import Security

protocol KeychainClient {
    func locateCodexReferences() throws -> [KeychainReference]
    func referenceExists(_ reference: KeychainReference) -> Bool
}

struct SecurityKeychainClient: KeychainClient {
    private static let candidateServices = [
        "Codex",
        "OpenAI",
        "com.openai.codex",
        "com.openai.chat",
        "chatgpt"
    ]

    func locateCodexReferences() throws -> [KeychainReference] {
        var references: [KeychainReference] = []

        for service in Self.candidateServices {
            references.append(contentsOf: try genericPasswordReferences(service: service))
            references.append(contentsOf: try internetPasswordReferences(server: service))
        }

        return Array(Set(references))
    }

    func referenceExists(_ reference: KeychainReference) -> Bool {
        let status: OSStatus

        switch reference.itemKind {
        case .genericPassword:
            var query: [String: Any] = [
                kSecClass as String: kSecClassGenericPassword,
                kSecAttrService as String: reference.service,
                kSecReturnAttributes as String: true,
                kSecMatchLimit as String: kSecMatchLimitOne
            ]
            if let account = reference.account {
                query[kSecAttrAccount as String] = account
            }
            status = SecItemCopyMatching(query as CFDictionary, nil)
        case .internetPassword:
            var query: [String: Any] = [
                kSecClass as String: kSecClassInternetPassword,
                kSecAttrServer as String: reference.service,
                kSecReturnAttributes as String: true,
                kSecMatchLimit as String: kSecMatchLimitOne
            ]
            if let account = reference.account {
                query[kSecAttrAccount as String] = account
            }
            status = SecItemCopyMatching(query as CFDictionary, nil)
        }

        return status == errSecSuccess
    }

    private func genericPasswordReferences(service: String) throws -> [KeychainReference] {
        var result: CFTypeRef?
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecReturnAttributes as String: true,
            kSecMatchLimit as String: kSecMatchLimitAll
        ]
        let status = SecItemCopyMatching(query as CFDictionary, &result)

        guard status == errSecSuccess || status == errSecItemNotFound else {
            throw AppError.keychainUnavailable("查询通用密码项失败，状态码为 \(status)。")
        }

        guard
            status == errSecSuccess,
            let array = result as? [[String: Any]]
        else {
            return []
        }

        return array.map { item in
            KeychainReference(
                itemKind: .genericPassword,
                service: service,
                account: item[kSecAttrAccount as String] as? String,
                label: item[kSecAttrLabel as String] as? String,
                accessGroup: item[kSecAttrAccessGroup as String] as? String
            )
        }
    }

    private func internetPasswordReferences(server: String) throws -> [KeychainReference] {
        var result: CFTypeRef?
        let query: [String: Any] = [
            kSecClass as String: kSecClassInternetPassword,
            kSecAttrServer as String: server,
            kSecReturnAttributes as String: true,
            kSecMatchLimit as String: kSecMatchLimitAll
        ]
        let status = SecItemCopyMatching(query as CFDictionary, &result)

        guard status == errSecSuccess || status == errSecItemNotFound else {
            throw AppError.keychainUnavailable("查询互联网密码项失败，状态码为 \(status)。")
        }

        guard
            status == errSecSuccess,
            let array = result as? [[String: Any]]
        else {
            return []
        }

        return array.map { item in
            KeychainReference(
                itemKind: .internetPassword,
                service: server,
                account: item[kSecAttrAccount as String] as? String,
                label: item[kSecAttrLabel as String] as? String,
                accessGroup: item[kSecAttrAccessGroup as String] as? String
            )
        }
    }
}

final class KeychainCredentialStore: CredentialStore {
    private let keychainClient: KeychainClient

    init(keychainClient: KeychainClient = SecurityKeychainClient()) {
        self.keychainClient = keychainClient
    }

    func captureCurrentState(into profileDirectory: URL, environment: CodexInstallation) throws -> CredentialCaptureResult {
        let references = try keychainClient.locateCodexReferences()
        return CredentialCaptureResult(
            capturedArtifacts: [],
            keychainReferences: references,
            storageMode: references.isEmpty ? .fileBacked : .keychainBacked,
            warnings: []
        )
    }

    func validate(profile: CodexProfile, environment: CodexInstallation) throws -> ProfileValidationResult {
        guard !profile.keychainReferences.isEmpty else {
            return ProfileValidationResult(isValid: true, warnings: [], requiresReauthentication: false)
        }

        var warnings: [String] = []

        for reference in profile.keychainReferences where !keychainClient.referenceExists(reference) {
            warnings.append("缺少钥匙串项目：\(reference.displayName)")
        }

        return ProfileValidationResult(
            isValid: true,
            warnings: warnings,
            requiresReauthentication: !warnings.isEmpty
        )
    }

    func backupCurrentState(to checkpointDirectory: URL, environment: CodexInstallation) throws -> CredentialCheckpoint {
        CredentialCheckpoint(rootDirectoryPath: checkpointDirectory.path)
    }

    func restore(profile: CodexProfile, checkpoint: CredentialCheckpoint?, environment: CodexInstallation) throws -> CredentialRestoreResult {
        let validation = try validate(profile: profile, environment: environment)
        return CredentialRestoreResult(
            warnings: validation.warnings,
            requiresReauthentication: validation.requiresReauthentication
        )
    }

    func rollback(using checkpoint: CredentialCheckpoint, environment: CodexInstallation) throws {
    }
}
