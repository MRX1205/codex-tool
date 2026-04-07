import Foundation

enum CapturedArtifactKind: String, Codable, Sendable {
    case sensitiveCredentialFile
    case configurationFile
    case supplementalFile
}

struct CapturedArtifact: Identifiable, Codable, Hashable, Sendable {
    var id: UUID
    var relativePath: String
    var kind: CapturedArtifactKind
    var required: Bool
    var byteCount: Int64
    var sha256: String?
    var capturedAt: Date

    init(
        id: UUID = UUID(),
        relativePath: String,
        kind: CapturedArtifactKind,
        required: Bool,
        byteCount: Int64,
        sha256: String?,
        capturedAt: Date = Date()
    ) {
        self.id = id
        self.relativePath = relativePath
        self.kind = kind
        self.required = required
        self.byteCount = byteCount
        self.sha256 = sha256
        self.capturedAt = capturedAt
    }
}
