import XCTest

@testable import BackSweepCore

final class MolePromptTests: XCTestCase {
    private let systemCaches = "➤ System caches need sudo. Enter continue, Space skip: "

    func testTheQuestionAboutSystemCachesCanBeAnsweredWithButtons() {
        XCTAssertEqual(MolePrompt(line: systemCaches, hidesInput: true, hasTyped: false), .systemCaches)
    }

    func testALetterAtThatQuestionStartsThePassword() {
        // A Space sent now would end up inside the password.
        XCTAssertEqual(MolePrompt(line: systemCaches, hidesInput: true, hasTyped: true), .password)
    }

    func testSudoAsksForThePasswordWithTheInputHidden() {
        XCTAssertEqual(MolePrompt(line: "Password:", hidesInput: true, hasTyped: false), .password)
        XCTAssertNil(MolePrompt(line: "Password managers cache", hidesInput: false, hasTyped: false))
    }

    func testOtherHiddenAnswersAreNotAPassword() {
        // Return detaches the disk image here, so nothing may invite to press it.
        let line = "  ☞ Detach now? Enter confirm / Space cancel: "
        XCTAssertNil(MolePrompt(line: line, hidesInput: true, hasTyped: false))
    }
}
