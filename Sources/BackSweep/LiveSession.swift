import BackSweepCore
import SwiftUI

/// One run of `mo clean` or `mo optimize` in the terminal of the bubble.
@MainActor
final class LiveSession: ObservableObject {
    enum Phase: Equatable {
        case ready
        case running
        case finished(exitCode: Int32)
        case failed(String)

        /// Control-C and a termination signal are the user's own doing.
        var wasStopped: Bool { self == .finished(exitCode: 130) || self == .finished(exitCode: 143) }

        var hasFailed: Bool {
            switch self {
            case .ready, .running: false
            case .finished(let code): code != 0 && !wasStopped
            case .failed: true
            }
        }
    }

    let task: MoleTask
    var onPhaseChange: () -> Void = {}

    @Published private(set) var phase = Phase.ready {
        didSet { onPhaseChange() }
    }
    @Published private(set) var screen = TerminalScreen(columns: 88, rows: 24)
    /// The command hides what is typed, so a password may be expected.
    @Published private(set) var hidesInput = false

    private let executable: URL
    private var terminal: PseudoTerminal?
    private let output = OutputBuffer()

    init(task: MoleTask, executable: URL) {
        self.task = task
        self.executable = executable
    }

    var offersSkip: Bool {
        phase == .running && MolePrompt.offersSkip(screen.text(at: screen.cursor.line))
    }

    func start() {
        guard phase == .ready else { return }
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

    func send(_ text: String) {
        terminal?.send(Data(text.utf8))
    }

    func interrupt() {
        terminal?.interrupt()
    }

    private func refresh() {
        let data = output.take()
        if !data.isEmpty { screen.feed(data) }
        hidesInput = phase == .running && terminal?.echoesInput == false
    }

    private func finish(_ code: Int32) {
        phase = .finished(exitCode: code)
        refresh()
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
