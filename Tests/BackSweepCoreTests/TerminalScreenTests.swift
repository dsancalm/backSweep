import XCTest

@testable import BackSweepCore

final class TerminalScreenTests: XCTestCase {
    private func screen(_ output: String, columns: Int = 40, rows: Int = 5) -> TerminalScreen {
        var screen = TerminalScreen(columns: columns, rows: rows)
        screen.feed(Data(output.utf8))
        return screen
    }

    private func text(_ screen: TerminalScreen) -> [String] {
        (0..<screen.lineCount).map(screen.text(at:))
    }

    func testMoleSpinnerRedrawsItsOwnLine() {
        // start_inline_spinner prints "\r", the text and an erase, many times a second.
        let screen = screen("\r| Scanning...\u{1B}[K\r/ Scanning...\u{1B}[K\r\u{1B}[2K✓ Done\r\n")
        XCTAssertEqual(text(screen), ["✓ Done", ""])
    }

    func testMoleReplacesTheHeadingOfAnEmptySection() {
        let screen = screen("➤ Browsers\r\n\u{1B}[1A\r\u{1B}[2K➤ Developer tools\r\n")
        XCTAssertEqual(text(screen), ["➤ Developer tools", ""])
    }

    func testClearScreenKeepsTheScrollback() {
        let screen = screen("1\r\n2\r\n3\r\n4\r\n5\r\n6\r\n\u{1B}[2J\u{1B}[HClean Your Mac")
        XCTAssertEqual(text(screen).prefix(2), ["1", "2"])
        XCTAssertEqual(screen.text(at: 2), "Clean Your Mac")
        XCTAssertEqual(screen.cursor.line, 2)
    }

    func testColorsBecomeRuns() {
        let screen = screen("\u{1B}[0;32m✓\u{1B}[0m Chrome \u{1B}[1;35mbig\u{1B}[0m")
        let runs = screen.runs(at: 0)
        XCTAssertEqual(runs.map(\.text), ["✓", " Chrome ", "big"])
        XCTAssertEqual(runs[0].style.foreground, 2)
        XCTAssertNil(runs[1].style.foreground)
        XCTAssertTrue(runs[2].style.bold)
    }

    func testExtendedColorsDoNotLeakIntoOtherAttributes() {
        // In "38;5;7" the 7 is a color, not "inverse".
        let runs = screen("\u{1B}[38;5;7mA\u{1B}[38;2;1;2;7mB").runs(at: 0)
        XCTAssertEqual(runs.first?.style.foreground, 7)
        XCTAssertFalse(runs.contains { $0.style.inverse })
    }

    func testTheProgramStatusSequenceIsNotShown() {
        XCTAssertEqual(text(screen("\u{1B}]7501;state=working:app=mole\u{1B}\\Hello")), ["Hello"])
        XCTAssertEqual(text(screen("\u{1B}]0;title\u{07}Hello")), ["Hello"])
    }

    func testACharacterSplitBetweenTwoReadsIsNotBroken() {
        var screen = TerminalScreen(columns: 10, rows: 2)
        for byte in Data("➤ ñ".utf8) { screen.feed(Data([byte])) }
        XCTAssertEqual(screen.text(at: 0), "➤ ñ")
    }

    func testInvalidBytesDoNotBlockTheOutput() {
        var screen = TerminalScreen(columns: 10, rows: 2)
        screen.feed(Data([0xE2]))
        screen.feed(Data("ok".utf8))
        XCTAssertTrue(screen.text(at: 0).hasSuffix("ok"))
    }

    func testLongLinesWrapAtTheWindowWidth() {
        XCTAssertEqual(text(screen("abcdef", columns: 4)), ["abcd", "ef"])
    }

    func testCursorMovesAreClampedToTheScreen() {
        let screen = screen("\u{1B}[999A\u{1B}[999DX\u{1B}[999;999HY", columns: 4, rows: 3)
        XCTAssertEqual(screen.text(at: 0), "X")
        XCTAssertEqual(screen.text(at: 2), "   Y")
    }

    func testCursorVisibility() {
        XCTAssertFalse(screen("\u{1B}[?25l").isCursorVisible)
        XCTAssertTrue(screen("\u{1B}[?25l\u{1B}[?25h").isCursorVisible)
    }

    func testScrollbackHasALimitSoALongRunDoesNotFillTheMemory() {
        var screen = TerminalScreen(columns: 10, rows: 5)
        screen.feed(Data((0..<6_000).map { "\($0)\r\n" }.joined().utf8))
        XCTAssertEqual(screen.lineCount, TerminalScreen.maximumLines)
        XCTAssertEqual(screen.text(at: screen.lineCount - 2), "5999")
    }
}
