import Foundation

/// Small terminal emulator: the subset of VT100 that Mole, sudo and Homebrew print.
/// shortcut: every character takes one column, so tables with CJK or emoji can look misaligned.
public struct TerminalScreen: Sendable {
    public struct Style: Equatable, Sendable {
        public var bold = false
        public var dim = false
        public var inverse = false
        /// ANSI color, 0 to 15. `nil` is the default text color.
        public var foreground: Int?
    }

    public struct Run: Equatable, Sendable {
        public var text: String
        public var style: Style
    }

    private struct Cell: Equatable {
        var character: Character = " "
        var style = Style()
    }

    private enum ParserState {
        case ground
        case escape
        /// `ESC (` and similar sequences carry one more byte that does not matter here.
        case charset
        case csi(String)
        /// Operating system commands end with BEL or `ESC \`.
        case string(sawEscape: Bool)
    }

    static let maximumLines = 5_000

    public let columns: Int
    public let rows: Int
    public private(set) var isCursorVisible = true

    private var lines: [[Cell]] = [[]]
    /// Index in `lines` of the first row on screen. Everything above it is scrollback.
    private var top = 0
    private var cursorRow = 0
    private var cursorColumn = 0
    private var savedCursor = (row: 0, column: 0)
    private var style = Style()
    private var state = ParserState.ground
    private var undecoded = Data()

    public init(columns: Int, rows: Int) {
        self.columns = columns
        self.rows = rows
    }

    // MARK: Output

    public var lineCount: Int { lines.count }

    /// Position of the cursor in the same coordinates as `runs(at:)`.
    public var cursor: (line: Int, column: Int) { (top + cursorRow, cursorColumn) }

    public func text(at line: Int) -> String {
        String(lines[line].map(\.character))
    }

    public func runs(at line: Int) -> [Run] {
        var runs: [Run] = []
        for cell in lines[line] {
            if runs.last?.style == cell.style {
                runs[runs.count - 1].text.append(cell.character)
            } else {
                runs.append(Run(text: String(cell.character), style: cell.style))
            }
        }
        return runs
    }

    // MARK: Input

    public mutating func feed(_ data: Data) {
        undecoded.append(data)
        let complete = undecoded.count - Self.incompleteSuffixLength(undecoded)
        let text = String(decoding: undecoded.prefix(complete), as: UTF8.self)
        undecoded = Data(undecoded.dropFirst(complete))
        for scalar in text.unicodeScalars { consume(scalar) }
    }

    /// Bytes at the end that start a UTF-8 character still waiting for the rest.
    private static func incompleteSuffixLength(_ data: Data) -> Int {
        for (index, byte) in data.suffix(3).reversed().enumerated() {
            let length = index + 1
            if byte & 0b1100_0000 == 0b1000_0000 { continue }
            let expected = byte >= 0xF0 ? 4 : byte >= 0xE0 ? 3 : byte >= 0xC0 ? 2 : 1
            return expected > length ? length : 0
        }
        return 0
    }

    private mutating func consume(_ scalar: Unicode.Scalar) {
        switch state {
        case .ground: consumeGround(scalar)
        case .escape: consumeEscape(scalar)
        case .charset: state = .ground
        case .csi(let parameters):
            switch scalar.value {
            case 0x20...0x3F: state = .csi(parameters + String(scalar))
            case 0x40...0x7E:
                state = .ground
                runCSI(parameters, final: Character(scalar))
            default: state = .ground
            }
        case .string(let sawEscape):
            if scalar.value == 0x07 || (sawEscape && scalar == "\\") {
                state = .ground
            } else {
                state = .string(sawEscape: scalar.value == 0x1B)
            }
        }
    }

    private mutating func consumeGround(_ scalar: Unicode.Scalar) {
        switch scalar.value {
        case 0x1B: state = .escape
        case 0x0A, 0x0B, 0x0C: lineFeed()
        case 0x0D: cursorColumn = 0
        case 0x08: cursorColumn = max(0, cursorColumn - 1)
        case 0x09: cursorColumn = min(columns - 1, (cursorColumn / 8 + 1) * 8)
        case 0x00..<0x20, 0x7F: break
        default: write(scalar)
        }
    }

    private mutating func consumeEscape(_ scalar: Unicode.Scalar) {
        state = .ground
        switch scalar {
        case "[": state = .csi("")
        case "]", "P", "_", "^": state = .string(sawEscape: false)
        case "(", ")", "#", "%": state = .charset
        case "7": savedCursor = (cursorRow, cursorColumn)
        case "8": moveCursor(row: savedCursor.row, column: savedCursor.column)
        case "D": lineFeed()
        case "E":
            cursorColumn = 0
            lineFeed()
        case "M": cursorRow = max(0, cursorRow - 1)
        default: break
        }
    }

    // MARK: Writing

    private mutating func write(_ scalar: Unicode.Scalar) {
        if scalar.properties.generalCategory == .nonspacingMark || scalar.properties.generalCategory == .enclosingMark
            || scalar.properties.isVariationSelector || scalar.value == 0x200D
        {
            combineWithPrevious(scalar)
            return
        }
        if cursorColumn >= columns {
            cursorColumn = 0
            lineFeed()
        }
        let row = top + cursorRow
        ensureRow(row)
        if lines[row].count <= cursorColumn {
            lines[row] += Array(repeating: Cell(), count: cursorColumn - lines[row].count + 1)
        }
        lines[row][cursorColumn] = Cell(character: Character(scalar), style: style)
        cursorColumn += 1
    }

    private mutating func combineWithPrevious(_ scalar: Unicode.Scalar) {
        let row = top + cursorRow
        guard cursorColumn > 0, row < lines.count, cursorColumn <= lines[row].count else { return }
        var text = String(lines[row][cursorColumn - 1].character)
        text.unicodeScalars.append(scalar)
        if text.count == 1 { lines[row][cursorColumn - 1].character = Character(text) }
    }

    private mutating func lineFeed() {
        if cursorRow < rows - 1 {
            cursorRow += 1
        } else {
            top += 1
        }
        ensureRow(top + cursorRow)
        let excess = lines.count - Self.maximumLines
        if excess > 0 {
            lines.removeFirst(excess)
            top -= excess
        }
    }

    private mutating func ensureRow(_ row: Int) {
        while lines.count <= row { lines.append([]) }
    }

    private mutating func moveCursor(row: Int, column: Int) {
        cursorRow = min(max(row, 0), rows - 1)
        cursorColumn = min(max(column, 0), columns - 1)
        ensureRow(top + cursorRow)
    }

    // MARK: Control sequences

    private mutating func runCSI(_ parameters: String, final: Character) {
        if parameters.hasPrefix("?") {
            if parameters.dropFirst().split(separator: ";").contains("25") {
                if final == "h" { isCursorVisible = true }
                if final == "l" { isCursorVisible = false }
            }
            return
        }
        let values = parameters.split(separator: ";", omittingEmptySubsequences: false).map { Int($0) ?? 0 }
        let first = values.first ?? 0
        // Clamped because the count comes from the program and moves the cursor at most one screen.
        let count = min(max(first, 1), max(rows, columns))
        switch final {
        case "A": moveCursor(row: cursorRow - count, column: cursorColumn)
        case "B": moveCursor(row: cursorRow + count, column: cursorColumn)
        case "C": moveCursor(row: cursorRow, column: cursorColumn + count)
        case "D": moveCursor(row: cursorRow, column: cursorColumn - count)
        case "E": moveCursor(row: cursorRow + count, column: 0)
        case "F": moveCursor(row: cursorRow - count, column: 0)
        case "G": moveCursor(row: cursorRow, column: count - 1)
        case "H", "f":
            moveCursor(
                row: min(max(first, 1), rows) - 1, column: min(max(values.dropFirst().first ?? 1, 1), columns) - 1)
        case "J": eraseDisplay(first)
        case "K": eraseLine(top + cursorRow, mode: first)
        case "m": applyStyle(values.isEmpty ? [0] : values)
        case "s": savedCursor = (cursorRow, cursorColumn)
        case "u": moveCursor(row: savedCursor.row, column: savedCursor.column)
        default: break
        }
    }

    private mutating func eraseDisplay(_ mode: Int) {
        let current = top + cursorRow
        ensureRow(current)
        switch mode {
        case 0:
            eraseLine(current, mode: 0)
            lines.removeSubrange((current + 1)...)
        case 1:
            for row in top..<current { lines[row] = [] }
            eraseLine(current, mode: 1)
        default:
            lines.removeSubrange(top...)
            ensureRow(current)
        }
    }

    private mutating func eraseLine(_ row: Int, mode: Int) {
        ensureRow(row)
        switch mode {
        case 0: lines[row] = Array(lines[row].prefix(cursorColumn))
        case 1:
            for column in 0..<min(cursorColumn + 1, lines[row].count) { lines[row][column] = Cell() }
        default: lines[row] = []
        }
    }

    private mutating func applyStyle(_ values: [Int]) {
        var index = 0
        while index < values.count {
            let value = values[index]
            switch value {
            case 0: style = Style()
            case 1: style.bold = true
            case 2: style.dim = true
            case 7: style.inverse = true
            case 22:
                style.bold = false
                style.dim = false
            case 27: style.inverse = false
            case 30...37: style.foreground = value - 30
            case 39: style.foreground = nil
            case 90...97: style.foreground = value - 90 + 8
            case 38, 48:
                // Extended colors: `38;5;n` or `38;2;r;g;b`. Only the first 16 of the palette are kept.
                let isPalette = values.dropFirst(index + 1).first == 5
                if value == 38, isPalette, let color = values.dropFirst(index + 2).first {
                    style.foreground = (0...15).contains(color) ? color : nil
                }
                index += isPalette ? 2 : 4
            default: break
            }
            index += 1
        }
    }
}
