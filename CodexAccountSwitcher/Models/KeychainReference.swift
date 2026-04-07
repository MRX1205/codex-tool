import Foundation

enum KeychainReferenceKind: String, Codable, Sendable {
    case genericPassword
    case internetPassword
}

enum KeychainReferenceAvailability: String, Codable, Sendable {
    case unknown
    case available
    case missing
}

struct KeychainReference: Identifiable, Codable, Hashable, Sendable {
    var id: UUID
    var itemKind: KeychainReferenceKind
    var service: String
    var account: String?
    var label: String?
    var accessGroup: String?
    var availability: KeychainReferenceAvailability
    var lastValidatedAt: Date?

    init(
        id: UUID = UUID(),
        itemKind: KeychainReferenceKind,
        service: String,
        account: String? = nil,
        label: String? = nil,
        accessGroup: String? = nil,
        availability: KeychainReferenceAvailability = .unknown,
        lastValidatedAt: Date? = nil
    ) {
        self.id = id
        self.itemKind = itemKind
        self.service = service
        self.account = account
        self.label = label
        self.accessGroup = accessGroup
        self.availability = availability
        self.lastValidatedAt = lastValidatedAt
    }

    var displayName: String {
        let accountPart = account.map { " / \($0)" } ?? ""
        return "\(service)\(accountPart)"
    }
}
