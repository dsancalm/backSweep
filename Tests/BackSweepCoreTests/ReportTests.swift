import XCTest

@testable import BackSweepCore

/// The fixtures are the real output of Mole 1.77 on a GitHub runner with macOS 15.
/// If a new version of Mole changes its format, these are the tests to update.
final class ReportTests: XCTestCase {
    private func fixture(_ name: String) throws -> String {
        let url = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("Fixtures/\(name)")
        return try String(contentsOf: url, encoding: .utf8)
    }

    private func cleanReport() throws -> CleanReport {
        var report = CleanReport()
        for line in try fixture("clean.txt").components(separatedBy: "\n") { report.consume(line) }
        return report
    }

    private func report(_ lines: String...) -> CleanReport {
        var report = CleanReport()
        for line in lines { report.consume(line) }
        return report
    }

    func testReadsTheTotalThatMoleAnnounces() throws {
        let report = try cleanReport()
        XCTAssertTrue(report.isComplete)
        // npm, Corepack and pip clean their own caches, so there is more than Mole adds up.
        XCTAssertTrue(report.isPartial)
        XCTAssertEqual(report.totalBytes, 817_900_000)
        XCTAssertEqual(report.detailsPath, "/Users/runner/.config/mole/clean-list.txt")
    }

    func testReadsTheRowsOfEachSection() throws {
        let report = try cleanReport()
        XCTAssertEqual(report.categories.count, 15)
        let essentials = try XCTUnwrap(report.categories.first { $0.name == "User essentials" })
        XCTAssertEqual(
            essentials.items,
            [.init(label: "User app cache", bytes: 291_100_000), .init(label: "User app logs", bytes: 106_000)])
    }

    func testDoesNotCountWhatMoleOnlyMentions() throws {
        // "⊙ Simulator data · 1.71GB" is a hint: `mo clean` leaves it alone.
        let large = try XCTUnwrap(cleanReport().categories.first { $0.name == "Large files" })
        XCTAssertTrue(large.items.isEmpty)
    }

    func testTheChartAddsUpToTheTotalThatMoleAnnounces() throws {
        // Mole prints the system rows without a size, so without the list the chart would miss 300 MB.
        var report = try cleanReport()
        report.applyDetails(try fixture("clean-list.txt"))
        for grouping in ChartGrouping.allCases {
            let total = Breakdown(report: report, grouping: grouping, minimumBytes: 0).totalBytes
            XCTAssertEqual(Double(total), Double(report.totalBytes), accuracy: 1_000_000, "\(grouping)")
        }
        XCTAssertEqual(report.categories.first?.name, "System")
        XCTAssertEqual(report.categories.first?.bytes, 306_228_000)
    }

    func testGroupsTheListByTheFolderThatAPersonWouldRecognize() throws {
        var report = try cleanReport()
        report.applyDetails(try fixture("clean-list.txt"))
        let slices = Breakdown(report: report, grouping: .folder, minimumBytes: 0).slices
        XCTAssertEqual(slices.prefix(3).map(\.name), ["diagnostics/Persist", "Caches/bazel", "C/clang"])
    }

    func testThePathsInsideAnotherOneAreNotCountedTwice() {
        var report = report("➤ Browsers")
        report.applyDetails(
            """
            === Browsers ===
            /Users/me/Library/Caches/Arc  # 2.0MB, 3 items
            /Users/me/Library/Caches/Arc/Code  # 1.0MB, counted under /Users/me/Library/Caches/Arc
            /Users/me/Library/Caches/Other  # size unknown
            """)
        XCTAssertEqual(report.categories.first?.bytes, 2_000_000)
    }

    func testAListThatCannotBeReadLeavesTheChartAsItWas() {
        for list in ["", "Browsers: 1.5MB"] {
            var report = report("➤ Browsers", "  ○ Chrome · 2 items, 1.5MB dry")
            report.applyDetails(list)
            for grouping in ChartGrouping.allCases {
                let total = Breakdown(report: report, grouping: grouping, minimumBytes: 0).totalBytes
                XCTAssertEqual(total, 1_500_000, "\(grouping)")
            }
        }
    }

    func testFoundButNotMeasuredIsNotTheSameAsNothing() {
        XCTAssertFalse(report("Potential space: 0B+ · 3 items").foundNothing)
        // Mole says "system already clean" after these rows, and a real cleanup would still run them.
        XCTAssertFalse(report("➤ Developer tools", "  ○ npm cache · would clean").foundNothing)
        XCTAssertTrue(report("➤ Developer tools", "  ○ pip cache · would skip (whitelist)").foundNothing)
        XCTAssertTrue(report("Potential space: 0B · 0 items").foundNothing)
    }

    func testOnlyWhatAnotherToolDeletesIsMissingFromTheTotal() {
        let total = "Potential space: 12.34GB · 40 items"
        // Mole measures these and adds its own "+" when it cannot.
        for row in [
            "Trash · would empty, 5 items", "Orphaned services · 2 found dry",
            "Orphaned app container stubs, 3 stubs dry",
            "Chrome Service Worker, would clean 12.0MB, 3 protected", "Chrome · 2 items, 1.5MB dry",
        ] {
            XCTAssertFalse(report("➤ User essentials", "  ○ " + row, total).isPartial, row)
        }
        for row in [
            "npm cache · would clean", "Docker unused data · would prune dangling images",
            "Tart caches · would prune items older than 30 days (4.20GB)", "Homebrew cleanup · would free 1.2GB",
            "Homebrew cleanup · 3 items", "Homebrew · would cleanup",
        ] {
            XCTAssertTrue(report("➤ Developer tools", "  ○ " + row, total).isPartial, row)
        }
    }

    func testWhatIsInUseCanStillBeCleanedLater() {
        // If the app is closed before the cleanup, Mole deletes what this preview does not count.
        let some = report("Potential space: 800.0MB · 40 items", "Skipped in this preview · Xcode, Notion")
        XCTAssertEqual(some.skippedInUse, "Xcode, Notion")
        XCTAssertTrue(some.isPartial)
        let none = report("No additional reclaimable space detected.", "Skipped in this preview · Xcode")
        XCTAssertFalse(none.foundNothing)
    }

    func testASizeTooLargeToBeRealIsIgnored() {
        XCTAssertEqual(report("➤ Browsers", "  ○ Chrome · 999999999TB dry").totalBytes, 0)
    }

    func testAPlusSignMeansThatThereMayBeMore() {
        let report = report("Potential space: 12.34GB+ · 1,024 items")
        XCTAssertTrue(report.isPartial)
        XCTAssertEqual(report.totalBytes, 12_340_000_000)
    }

    func testKeepsARunningTotalUntilMolePrintsItsOwn() {
        let report = report("➤ Browsers", "  ○ Chrome · 2 items, 1.5MB dry", "  ○ Arc · 500KB dry")
        XCTAssertEqual(report.totalBytes, 2_000_000)
        XCTAssertEqual(report.currentSection, "Browsers")
        XCTAssertFalse(report.isComplete)
    }

    func testRowsWithOtherWordings() {
        let report = report(
            "➤ Browsers", "  ○ Chrome Service Worker, would clean 12.0MB, 3 protected",
            "  ○ Python bytecode cache · ~/code · 4 dirs, 2.0MB dry",
            "  ○ Go · would remove 3 old versions (1.20GB), keeping 1 most recent", "  ○ npm cache · would clean",
            "  ○ pip 24.1 · would skip (whitelist)")
        XCTAssertEqual(
            report.categories.first?.items,
            [
                .init(label: "Chrome Service Worker", bytes: 12_000_000),
                .init(label: "Python bytecode cache · ~/code", bytes: 2_000_000),
                .init(label: "Go", bytes: 1_200_000_000),
            ])
    }

    func testSaysThatSystemCachesAreMissingWhenThereIsNoAdministratorAccess() throws {
        XCTAssertTrue(
            report("◎ System caches need sudo, run sudo -v && mo clean --dry-run for full preview").excludesSystemCaches
        )
        XCTAssertFalse(try cleanReport().excludesSystemCaches)
    }

    func testReadsTheOptimizationPreview() throws {
        var report = OptimizeReport()
        for line in try fixture("optimize.txt").components(separatedBy: "\n") { report.consume(line) }
        XCTAssertTrue(report.isComplete)
        XCTAssertEqual(report.outcomes, [.applied: 4, .unchanged: 13, .skipped: 1, .unavailable: 1])
        // Every task ends in exactly one outcome, so a step that is not read shows up here.
        XCTAssertEqual(report.steps.count, 19)
        XCTAssertEqual(report.steps.first?.name, "Finder Cache Refresh")
        XCTAssertEqual(report.steps.first?.details, ["QuickLook thumbnails refreshed", "Icon services cache rebuilt"])
    }
}
