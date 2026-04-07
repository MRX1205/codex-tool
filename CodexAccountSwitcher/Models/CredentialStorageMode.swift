import Foundation

enum CredentialStorageMode: String, Codable, CaseIterable, Sendable {
    case fileBacked
    case keychainBacked
    case mixed

    var title: String {
        switch self {
        case .fileBacked:
            "文件型"
        case .keychainBacked:
            "钥匙串型"
        case .mixed:
            "混合"
        }
    }
}
