import XCTest

@testable import BackSweepCore

final class BreakdownTests: XCTestCase {
    private func report(_ lines: String...) -> CleanReport {
        var report = CleanReport()
        for line in lines { report.consume(line) }
        return report
    }

    func testOrdersCategoriesBySizeAndLeavesEmptyOnesOut() {
        let report = report(
            "➤ User essentials", "  ○ User app cache · 100.0MB dry", "➤ Browsers", "  ○ Chrome · 1.00GB dry",
            "➤ Virtualization")
        let slices = Breakdown(report: report, grouping: .category, minimumBytes: 0).slices
        XCTAssertEqual(slices.map(\.name), ["Browsers", "User essentials"])
        XCTAssertEqual(slices.map(\.bytes), [1_000_000_000, 100_000_000])
    }

    func testShowsThePrintedRowsUntilTheListOfFoldersIsReady() {
        let report = report("➤ Browsers", "  ○ Chrome · 2.0MB dry", "  ○ Safari · 5.0MB dry")
        let slices = Breakdown(report: report, grouping: .folder, minimumBytes: 0).slices
        XCTAssertEqual(slices.map(\.name), ["Safari", "Chrome"])
    }

    func testMinimumSizeMovesSmallPartsToTheRestWithoutLosingBytesOrColors() {
        let report = report(
            "➤ Browsers", "  ○ Chrome · 900.0MB dry", "  ○ Safari · 90.0MB dry", "  ○ Arc · 9.0MB dry")
        let all = Breakdown(report: report, grouping: .folder, minimumBytes: 0)
        let filtered = Breakdown(report: report, grouping: .folder, minimumBytes: 100_000_000)
        XCTAssertEqual(filtered.slices.map(\.name), ["Chrome", nil])
        XCTAssertEqual(filtered.totalBytes, all.totalBytes)
        XCTAssertEqual(filtered.slices.first?.id, all.slices.first?.id)
    }

    func testNeverShowsMorePartsThanTheColorsThatCanBeToldApart() {
        var report = CleanReport()
        report.consume("➤ Developer tools")
        for index in 1...10 { report.consume("  ○ Tool \(index) · \(index).0MB dry") }
        let breakdown = Breakdown(report: report, grouping: .folder, minimumBytes: 0)
        XCTAssertEqual(breakdown.slices.count, Breakdown.maximumNamedSlices + 1)
        XCTAssertNil(breakdown.slices.last?.name)
        XCTAssertEqual(breakdown.totalBytes, 55_000_000)
    }

    func testAnEmptyReportHasNoSlices() {
        XCTAssertTrue(Breakdown(report: CleanReport(), grouping: .category, minimumBytes: 0).slices.isEmpty)
    }
}
