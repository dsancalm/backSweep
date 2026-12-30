import BackSweepCore
import SwiftUI

/// Draws the terminal and sends it what the user types.
struct TerminalView: View {
    @ObservedObject var session: LiveSession

    var body: some View {
        // shortcut: it follows the end while Mole prints, even if the user has scrolled up.
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) {
                    ForEach(0..<session.screen.lineCount, id: \.self) { line in
                        TerminalLine(runs: session.screen.runs(at: line), cursorColumn: cursorColumn(in: line))
                            .equatable()
                            .id(line)
                    }
                }
                .padding(12)
            }
            .onChange(of: session.screen.lineCount) { count in
                proxy.scrollTo(count - 1, anchor: .bottom)
            }
        }
        .background(TerminalInput(send: session.send))
        .background(TerminalPalette.background, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(Theme.hairline))
        .environment(\.colorScheme, .dark)
    }

    private func cursorColumn(in line: Int) -> Int? {
        let cursor = session.screen.cursor
        guard session.phase == .running, session.screen.isCursorVisible, cursor.line == line else { return nil }
        return cursor.column
    }
}

private struct TerminalLine: View, Equatable {
    let runs: [TerminalScreen.Run]
    let cursorColumn: Int?

    var body: some View {
        Text(text)
            .font(.system(size: 12, design: .monospaced))
            .lineLimit(1)
            .fixedSize()
            .frame(height: 16, alignment: .leading)
    }

    private var text: AttributedString {
        var result = AttributedString()
        for run in runs {
            var part = AttributedString(run.text)
            let color = TerminalPalette.color(run.style)
            part.foregroundColor = run.style.inverse ? TerminalPalette.background : color
            if run.style.inverse { part.backgroundColor = color }
            if run.style.bold { part.font = .system(size: 12, weight: .bold, design: .monospaced) }
            result += part
        }
        if let cursorColumn {
            let missing = cursorColumn + 1 - result.characters.count
            if missing > 0 { result += AttributedString(String(repeating: " ", count: missing)) }
            let start = result.characters.index(result.startIndex, offsetBy: cursorColumn)
            result[start..<result.characters.index(after: start)].backgroundColor = TerminalPalette.cursor
        } else if result.characters.isEmpty {
            result = AttributedString(" ")
        }
        return result
    }
}

private enum TerminalPalette {
    static let background = Color(nsColor: NSColor(hex: 0x0B0C0E))
    static let cursor = Color.white.opacity(0.55)

    static func color(_ style: TerminalScreen.Style) -> Color {
        let color = style.foreground.map { Color(nsColor: NSColor(hex: colors[$0])) } ?? .white.opacity(0.88)
        return style.dim ? color.opacity(0.6) : color
    }

    private static let colors: [UInt32] = [
        0x5C5F66, 0xFF6B6B, 0x59D499, 0xFFC533, 0x6CB2FF, 0xD59BF6, 0x5FD7E0, 0xD6D8DC,
        0x7E828A, 0xFF8A8A, 0x7FE3B3, 0xFFD666, 0x93C8FF, 0xE3BAFA, 0x8DE6EC, 0xFFFFFF,
    ]
}

/// Takes the keyboard while the terminal is on screen. The keys go straight to the command.
private struct TerminalInput: NSViewRepresentable {
    let send: (String) -> Void

    func makeNSView(context: Context) -> KeyView {
        let view = KeyView()
        view.send = send
        return view
    }

    func updateNSView(_ view: KeyView, context: Context) {
        view.send = send
    }

    final class KeyView: NSView {
        var send: (String) -> Void = { _ in }

        override var acceptsFirstResponder: Bool { true }

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            window?.makeFirstResponder(self)
            setAccessibilityElement(true)
            setAccessibilityRole(.textField)
            setAccessibilityLabel(String(localized: "Terminal input"))
        }

        override func keyDown(with event: NSEvent) {
            switch event.keyCode {
            case 48: window?.selectNextKeyView(self)  // Tab: Mole does not use it, and keyboard users need it.
            case 123: send("\u{1B}[D")
            case 124: send("\u{1B}[C")
            case 125: send("\u{1B}[B")
            case 126: send("\u{1B}[A")
            default:
                // AppKit uses this private range for keys without a character, such as F1.
                guard let characters = event.characters, !characters.isEmpty,
                    !characters.unicodeScalars.contains(where: { (0xF700...0xF8FF).contains($0.value) })
                else { return }
                send(characters)
            }
        }

        /// The app has no Edit menu, so nothing else would answer Command-V.
        override func performKeyEquivalent(with event: NSEvent) -> Bool {
            guard event.modifierFlags.intersection(.deviceIndependentFlagsMask) == .command,
                event.charactersIgnoringModifiers == "v", window?.firstResponder === self
            else { return super.performKeyEquivalent(with: event) }
            if let text = NSPasteboard.general.string(forType: .string) { send(text) }
            return true
        }
    }
}
