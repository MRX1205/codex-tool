import Foundation

struct SwitchTransactionRecord: Codable, Identifiable, Sendable {
    var id: UUID
    var sourceProfileID: UUID?
    var targetProfileID: UUID?
    var phase: SwitchPhase
    var message: String
    var warnings: [String]
    var errorDescription: String?
    var rollbackAttempted: Bool
    var startedAt: Date
    var updatedAt: Date
    var checkpointDirectoryPath: String?

    init(
        id: UUID = UUID(),
        sourceProfileID: UUID? = nil,
        targetProfileID: UUID? = nil,
        phase: SwitchPhase = .idle,
        message: String = SwitchPhase.idle.displayMessage,
        warnings: [String] = [],
        errorDescription: String? = nil,
        rollbackAttempted: Bool = false,
        startedAt: Date = Date(),
        updatedAt: Date = Date(),
        checkpointDirectoryPath: String? = nil
    ) {
        self.id = id
        self.sourceProfileID = sourceProfileID
        self.targetProfileID = targetProfileID
        self.phase = phase
        self.message = message
        self.warnings = warnings
        self.errorDescription = errorDescription
        self.rollbackAttempted = rollbackAttempted
        self.startedAt = startedAt
        self.updatedAt = updatedAt
        self.checkpointDirectoryPath = checkpointDirectoryPath
    }

    mutating func advance(to phase: SwitchPhase, message: String? = nil, warnings: [String]? = nil) {
        self.phase = phase
        self.message = message ?? phase.displayMessage
        if let warnings {
            self.warnings = warnings
        }
        self.updatedAt = Date()
    }
}
