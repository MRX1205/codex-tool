import Foundation

struct SwitchStateMachine: Sendable {
    private(set) var phase: SwitchPhase = .idle

    private static let allowedTransitions: [SwitchPhase: Set<SwitchPhase>] = [
        .idle: [.validatingEnvironment],
        .validatingEnvironment: [.closingCodex, .failed],
        .closingCodex: [.snapshottingCurrent, .failed],
        .snapshottingCurrent: [.preparingRestore, .rollingBack, .failed],
        .preparingRestore: [.restoringFiles, .rollingBack, .failed],
        .restoringFiles: [.restoringKeychainBindings, .verifyingRestoredState, .rollingBack, .failed],
        .restoringKeychainBindings: [.verifyingRestoredState, .rollingBack, .failed],
        .verifyingRestoredState: [.relaunchingCodex, .rollingBack, .failed],
        .relaunchingCodex: [.completed, .rollingBack, .failed],
        .rollingBack: [.failed, .completed],
        .completed: [],
        .failed: []
    ]

    mutating func transition(to newPhase: SwitchPhase) throws {
        if phase == newPhase {
            return
        }

        let allowed = Self.allowedTransitions[phase, default: []]
        guard allowed.contains(newPhase) else {
            throw AppError.unsupportedState("状态无法从「\(phase.displayMessage)」切换到「\(newPhase.displayMessage)」。")
        }

        phase = newPhase
    }
}
