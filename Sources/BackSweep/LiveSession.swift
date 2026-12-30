import BackSweepCore
import SwiftUI

/// One run of `mo clean` or `mo optimize` in the terminal of the bubble.
@MainActor
final class LiveSession: ObservableObject {
    enum Phase: Equatable {
        case ready
        case running
        case finished(LiveOutcome)
        case failed(String)

        var hasFailed: Bool {
            switch self {
            case .ready, .running, .finished(.completed), .finished(.stopped): false
            case .finished(.failed), .failed: true
            }
        }
    }

    /// What fits in the bubble with a scroll bar at the side. There is no horizontal scroll.
    private static let columns = 82

    let task: MoleTask
    var onPhaseChange: () -> Void = {}

    @Published private(set) var phase = Phase.ready {
        didSet { onPhaseChange() }
    }
    @Published private(set) var screen = TerminalScreen(columns: LiveSession.columns, rows: 24)
    @Published private var hidesInput = false
    /// Mole can still take a moment to leave the step it is on.
    @Published private(set) var isStopping = false
    /// Line of the terminal where the user last typed something other than Space or Return.
    @Published private var typedLine: Int?

    private let executable: URL?
    private var terminal: PseudoTerminal?
    private let output = OutputBuffer()

    init(task: MoleTask, executable: URL?) {
        self.task = task
        self.executable = executable
    }

    var prompt: MolePrompt? {
        guard phase == .running else { return nil }
        let line = screen.cursor.line
        return MolePrompt(line: screen.text(at: line), hidesInput: hidesInput, hasTyped: typedLine == line)
    }

    func start() {
        guard phase == .ready else { return }
        guard let executable else {
            phase = .failed(NSLocalizedString("Mole is not installed", comment: ""))
            return
        }
        do {
            terminal = try PseudoTerminal(
                executable: executable, arguments: task.liveArguments, environment: MoleEnvironment.live(),
                columns: screen.columns, rows: screen.rows,
                onOutput: { [weak self, output] data in
                    // One redraw at most every 30 ms, however fast Mole prints.
                    guard output.append(data) else { return }
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.03) {
                        MainActor.assumeIsolated { self?.refresh() }
                    }
                },
                onExit: { [weak self] code in
                    DispatchQueue.main.async { MainActor.assumeIsolated { self?.finish(code) } }
                })
            phase = .running
        } catch {
            phase = .failed(error.localizedDescription)
        }
    }

    /// What comes from the keyboard. The buttons use `send`.
    func type(_ text: String) {
        if text == "\u{03}" { return interrupt() }
        if text != " ", text != "\r" { typedLine = screen.cursor.line }
        send(text)
    }

    func send(_ text: String) {
        terminal?.send(Data(text.utf8))
    }

    func interrupt() {
        isStopping = true
        terminal?.interrupt()
    }

    private func refresh() {
        let data = output.take()
        if !data.isEmpty { screen.feed(data) }
        hidesInput = phase == .running && terminal?.echoesInput == false
    }

    private func finish(_ code: Int32) {
        refresh()
        phase = .finished(LiveOutcome(task: task, exitCode: code, screen: screen))
        hidesInput = false
        terminal = nil
    }
}

/// Output waiting to be drawn. The terminal writes from its own queue and the window reads from the main one.
private final class OutputBuffer: @unchecked Sendable {
    private let lock = NSLock()
    private var data = Data()

    /// Returns true when it was empty, so only then a redraw has to be scheduled.
    func append(_ new: Data) -> Bool {
        lock.withLock {
            defer { data.append(new) }
            return data.isEmpty
        }
    }

    func take() -> Data {
        lock.withLock {
            defer { data = Data() }
            return data
        }
    }
}
