import BackSweepCore
import SwiftUI

/// Draws the terminal and sends it what the user types.
struct TerminalView: View {
    @ObservedObject var session: LiveSession
    /// Each change gives the keyboard back to the terminal.
    @State private var focusRequests = 0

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
            .onAppear {
                // Shown again after the menu put it away, the question of Mole can be past the first screen.
                DispatchQueue.main.async { proxy.scrollTo(session.screen.lineCount - 1, anchor: .bottom) }
            }
        }
        .onTapGesture { focusRequests += 1 }
        // The button that answered is gone, or a password is expected.
        .onChange(of: session.offersSkip) { _ in focusRequests += 1 }
        .onChange(of: session.hidesInput) { _ in focusRequests += 1 }
        .background(TerminalInput(send: session.send, focusRequests: focusRequests))
        .background(TerminalPalette.background, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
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
    let send: @MainActor (String) -> Void
    let focusRequests: Int

    func makeNSView(context: Context) -> KeyView {
        let view = KeyView()
        view.send = send
        return view
    }

    func updateNSView(_ view: KeyView, context: Context) {
        view.send = send
        guard view.focusRequests != focusRequests else { return }
        view.focusRequests = focusRequests
        view.window?.makeFirstResponder(view)
    }

    /// A text input client, so that accents typed with a dead key arrive as one letter.
    final class KeyView: NSView, NSTextInputClient {
        var send: @MainActor (String) -> Void = { _ in }
        var focusRequests = 0
        private var markedLength = 0
        private var keyEvent: NSEvent?

        override var acceptsFirstResponder: Bool { true }

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            window?.makeFirstResponder(self)
            // Without this a held key opens a list of accents instead of repeating, and the list would answer twice.
            UserDefaults.standard.set(false, forKey: "ApplePressAndHoldEnabled")
            setAccessibilityElement(true)
            setAccessibilityRole(.textField)
            setAccessibilityLabel(String(localized: "Terminal input"))
        }

        override func keyDown(with event: NSEvent) {
            // Shortcuts are not text. Command-A would add an "a" to a password that nobody can see.
            guard !event.modifierFlags.contains(.command) else { return }
            if markedLength > 0 { return interpret(event) }
            switch event.keyCode {
            case 48: window?.selectNextKeyView(self)  // Tab: Mole does not use it, and keyboard users need it.
            case 76: send("\r")  // Enter on the keypad. AppKit gives it the character of Control-C.
            case 123: send("\u{1B}[D")
            case 124: send("\u{1B}[C")
            case 125: send("\u{1B}[B")
            case 126: send("\u{1B}[A")
            default: interpret(event)
            }
        }

        private func interpret(_ event: NSEvent) {
            keyEvent = event
            interpretKeyEvents([event])
            keyEvent = nil
        }

        /// Return, Delete, Escape or Control-C. AppKit sees an editing command and the terminal needs the character.
        override func doCommand(by selector: Selector) {
            // AppKit uses this private range for keys without a character, such as F1.
            guard let characters = keyEvent?.characters,
                !characters.unicodeScalars.contains(where: { (0xF700...0xF8FF).contains($0.value) })
            else { return }
            send(characters)
        }

        func insertText(_ string: Any, replacementRange: NSRange) {
            markedLength = 0
            send((string as? NSAttributedString)?.string ?? string as? String ?? "")
        }

        func setMarkedText(_ string: Any, selectedRange: NSRange, replacementRange: NSRange) {
            markedLength = ((string as? NSAttributedString)?.string ?? string as? String ?? "").utf16.count
        }

        func unmarkText() { markedLength = 0 }
        func hasMarkedText() -> Bool { markedLength > 0 }
        func markedRange() -> NSRange { NSRange(location: markedLength > 0 ? 0 : NSNotFound, length: markedLength) }
        func selectedRange() -> NSRange { NSRange(location: 0, length: 0) }
        func validAttributesForMarkedText() -> [NSAttributedString.Key] { [] }
        func characterIndex(for point: NSPoint) -> Int { NSNotFound }

        func attributedSubstring(forProposedRange range: NSRange, actualRange: NSRangePointer?) -> NSAttributedString? {
            nil
        }

        func firstRect(forCharacterRange range: NSRange, actualRange: NSRangePointer?) -> NSRect {
            window?.convertToScreen(convert(bounds, to: nil)) ?? .zero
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
