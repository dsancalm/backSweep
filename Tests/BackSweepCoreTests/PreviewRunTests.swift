import XCTest

@testable import BackSweepCore

final class PreviewRunTests: XCTestCase {
    private let summary = "Dry run complete - no changes made"

    func testFinishesWhenMolePrintsItsSummary() {
        var run = PreviewRun(task: .clean)
        run.consume(line: summary)
        run.end(exitCode: 0)
        XCTAssertEqual(run.phase, .finished)
        XCTAssertNotNil(run.endedAt)
    }

    func testFailsWhenMoleReturnsAnError() {
        var run = PreviewRun(task: .clean)
        run.consume(line: summary)
        run.end(exitCode: 1)
        XCTAssertEqual(run.phase, .failed(exitCode: 1))
    }

    func testFailsWhenTheSummaryIsMissingBecauseTheTotalWouldBeWrong() {
        var run = PreviewRun(task: .clean)
        run.consume(line: "➤ Browsers")
        run.end(exitCode: 0)
        XCTAssertEqual(run.phase, .failed(exitCode: 0))
    }

    func testACancelledPreviewDoesNotTurnIntoAFailureWhenTheProcessEnds() {
        var run = PreviewRun(task: .optimize)
        run.cancel()
        run.end(exitCode: 143)
        XCTAssertEqual(run.phase, .cancelled)
    }

    func testKeepsTheReasonWhenMoleCannotStart() {
        var run = PreviewRun(task: .clean)
        run.failToStart("Permission denied")
        XCTAssertEqual(run.phase, .failed(exitCode: nil))
        XCTAssertEqual(run.log, ["Permission denied"])
    }
}
