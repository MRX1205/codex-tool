import XCTest
@testable import CodexAccountSwitcher

final class TransactionStateMachineTests: XCTestCase {
    func testHappyPathTransitionsAreAccepted() throws {
        var machine = SwitchStateMachine()

        try machine.transition(to: .validatingEnvironment)
        try machine.transition(to: .closingCodex)
        try machine.transition(to: .snapshottingCurrent)
        try machine.transition(to: .preparingRestore)
        try machine.transition(to: .restoringFiles)
        try machine.transition(to: .verifyingRestoredState)
        try machine.transition(to: .relaunchingCodex)
        try machine.transition(to: .completed)

        XCTAssertEqual(machine.phase, .completed)
    }

    func testFailurePathTransitionsThroughRollback() throws {
        var machine = SwitchStateMachine()

        try machine.transition(to: .validatingEnvironment)
        try machine.transition(to: .closingCodex)
        try machine.transition(to: .snapshottingCurrent)
        try machine.transition(to: .rollingBack)
        try machine.transition(to: .failed)

        XCTAssertEqual(machine.phase, .failed)
    }

    func testInvalidTransitionThrows() throws {
        var machine = SwitchStateMachine()
        try machine.transition(to: .validatingEnvironment)

        XCTAssertThrowsError(try machine.transition(to: .relaunchingCodex))
    }
}
