import Foundation

enum AccountType: String, Codable, CaseIterable, Identifiable, Sendable {
    case personal
    case business
    case custom

    var id: String { rawValue }

    var title: String {
        switch self {
        case .personal:
            "个人"
        case .business:
            "企业"
        case .custom:
            "自定义"
        }
    }

    var shortTag: String {
        switch self {
        case .personal:
            "个"
        case .business:
            "企"
        case .custom:
            "自"
        }
    }

    var systemImage: String {
        switch self {
        case .personal:
            "person.crop.circle"
        case .business:
            "building.2.crop.circle"
        case .custom:
            "person.2.crop.square.stack"
        }
    }
}
