import XCTest

@testable import BackSweepCore

final class MoleTaskTests: XCTestCase {
    func testEveryPreviewIsADryRunSoTheBackgroundCanNeverDeleteAnything() {
        for task in MoleTask.allCases {
            XCTAssertEqual(task.previewArguments, [task.rawValue, "--dry-run"])
        }
    }

    func testPathStartsWithHomebrewEvenWhenTheAppStartsWithAMinimalOne() {
        let path = MoleEnvironment.preview(base: ["PATH": "/usr/bin:/custom"])["PATH"]
        XCTAssertEqual(path, "/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin:/custom")
    }

    func testNoStepOfMoleOutlivesIt() {
        // A test of PreviewProcess checks them against the real file of Mole.
        for environment in [MoleEnvironment.preview(base: [:]), MoleEnvironment.live(base: [:])] {
            XCTAssertEqual(environment["MO_TIMEOUT_INITIALIZED"], "1")
            XCTAssertEqual(environment["MO_TIMEOUT_BIN"], "")
            XCTAssertEqual(environment["MO_TIMEOUT_PERL_BIN"], "/usr/bin/perl")
        }
    }

    func testOnlyTheVisibleTerminalAsksForColors() {
        XCTAssertEqual(MoleEnvironment.preview(base: [:])["NO_COLOR"], "1")
        XCTAssertNil(MoleEnvironment.live(base: ["NO_COLOR": "1"])["NO_COLOR"])
    }
}
