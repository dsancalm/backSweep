import XCTest

@testable import BackSweepCore

final class PreviewProcessTests: XCTestCase {
    private var directory: URL!

    override func setUpWithError() throws {
        directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try FileManager.default.removeItem(at: directory)
    }

    private func script(_ body: String) throws -> URL {
        let url = directory.appendingPathComponent("mo")
        try Data("#!/bin/bash\n\(body)\n".utf8).write(to: url)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: url.path)
        return url
    }

    func testLaunchesADryRunAndDeliversBothOutputsBeforeTheExitCode() async throws {
        let mole = try script("echo \"$@\"; echo warning >&2; printf 'no newline'; exit 3")
        var events: [PreviewProcess.Event] = []
        for await event in try PreviewProcess(executable: mole, task: .clean).start() { events.append(event) }
        XCTAssertEqual(events, [.line("clean --dry-run"), .line("warning"), .line("no newline"), .exited(3)])
    }

    func testMoleCannotAskForInput() async throws {
        let mole = try script("if read -r answer; then echo asked; else echo closed; fi")
        var lines: [PreviewProcess.Event] = []
        for await event in try PreviewProcess(executable: mole, task: .clean).start() { lines.append(event) }
        XCTAssertEqual(lines.first, .line("closed"))
    }

    /// Repeated because the signal can arrive in the middle of the launch of a child.
    func testCancelAlsoStopsTheProcessesThatMoleStarted() async throws {
        let marker = directory.appendingPathComponent("survived")
        let mole = try script("echo ready; (sleep 2; touch '\(marker.path)') ; echo never")
        for _ in 1...30 {
            let preview = PreviewProcess(executable: mole, task: .clean)
            let start = Date()
            for await event in try preview.start() where event == .line("ready") { preview.cancel() }
            XCTAssertLessThan(Date().timeIntervalSince(start), 1.9)
        }
        try await Task.sleep(nanoseconds: 2_500_000_000)
        XCTAssertFalse(FileManager.default.fileExists(atPath: marker.path))
    }

    func testCancelStopsAChildThatIgnoresTheFirstSignalAfterMoleHasEnded() async throws {
        let marker = directory.appendingPathComponent("survived")
        let mole = try script("(trap '' TERM; echo ready; sleep 4; touch '\(marker.path)') ; echo never")
        let preview = PreviewProcess(executable: mole, task: .clean)
        for await event in try preview.start() where event == .line("ready") { preview.cancel() }
        try await Task.sleep(nanoseconds: 3_000_000_000)
        XCTAssertFalse(FileManager.default.fileExists(atPath: marker.path))
    }

    /// With `timeout` of coreutils installed, as in CI, the step would outlive Mole.
    func testCancelStopsAStepWithTheTimeLimitOfTheRealMole() async throws {
        let library = "/opt/homebrew/opt/mole/libexec/lib/core/timeout.sh"
        try XCTSkipUnless(FileManager.default.fileExists(atPath: library), "Mole is not installed")
        let marker = directory.appendingPathComponent("survived")
        let mole = try script(
            "source \(library); run_with_timeout 10 bash -c \"echo ready; sleep 4; touch '\(marker.path)'\"")
        let preview = PreviewProcess(executable: mole, task: .clean)
        var isReady = false
        for await event in try preview.start() where event == .line("ready") {
            isReady = true
            preview.cancel()
        }
        XCTAssertTrue(isReady)
        try await Task.sleep(nanoseconds: 4_500_000_000)
        XCTAssertFalse(FileManager.default.fileExists(atPath: marker.path))
    }

    func testAMissingExecutableIsReportedAsAnError() {
        let missing = directory.appendingPathComponent("missing")
        XCTAssertThrowsError(try PreviewProcess(executable: missing, task: .clean).start())
    }
}
