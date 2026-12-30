import XCTest

@testable import BackSweepCore

final class LiveOutcomeTests: XCTestCase {
    private func outcome(_ task: MoleTask, _ exitCode: Int32, _ output: String) -> LiveOutcome {
        var screen = TerminalScreen(columns: 80, rows: 24)
        screen.feed(Data(output.replacingOccurrences(of: "\n", with: "\r\n").utf8))
        return LiveOutcome(task: task, exitCode: exitCode, screen: screen)
    }

    func testACommandWithItsSummaryIsCompleted() {
        XCTAssertEqual(outcome(.clean, 0, "\u{1B}[1;35mCleanup complete\u{1B}[0m\nFree space: 10GB"), .completed)
        XCTAssertEqual(outcome(.optimize, 0, "Optimization Complete\n"), .completed)
    }

    func testLeavingAtTheQuestionOfMoleIsNotAFinishedCleanup() {
        // Mole returns 0, and saying that the Mac is clean would be false.
        XCTAssertEqual(outcome(.clean, 0, "➤ System caches need sudo.\nCanceled\n"), .stopped)
    }

    func testStoppingItIsNotAFailure() {
        XCTAssertEqual(outcome(.clean, 130, "Cleanup interrupted\n"), .stopped)
        XCTAssertEqual(outcome(.optimize, 143, ""), .stopped)
    }

    func testAnOptimizationWithAFailedCheckStillReachedItsEnd() {
        XCTAssertEqual(outcome(.optimize, 1, "Optimization Complete\n12 unchanged | 1 failed"), .completed)
        XCTAssertEqual(outcome(.optimize, 1, "Cannot read the disk\n"), .failed(exitCode: 1))
    }

    func testAnIncompleteCleanupIsAFailure() {
        XCTAssertEqual(outcome(.clean, 1, "Cleanup incomplete\n"), .failed(exitCode: 1))
    }
}
