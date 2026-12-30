/// How a real command ended.
public enum LiveOutcome: Equatable, Sendable {
    case completed
    case stopped
    case failed(exitCode: Int32)

    /// The exit code is not enough. Mole returns 0 when the user leaves at its question with Escape, and 1 when a
    /// single optimization fails. Its closing summary tells a finished run from one that was left halfway.
    public init(task: MoleTask, exitCode: Int32, screen: TerminalScreen) {
        let summary = task == .clean ? "Cleanup complete" : "Optimization Complete"
        let hasSummary = (0..<screen.lineCount).contains { screen.text(at: $0).hasPrefix(summary) }
        switch exitCode {
        case 130, 143: self = .stopped  // Control-C and a termination signal.
        case 0: self = hasSummary ? .completed : .stopped
        default: self = task == .optimize && hasSummary ? .completed : .failed(exitCode: exitCode)
        }
    }
}
