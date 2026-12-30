import Foundation

/// State of one background preview: running, finished, failed or cancelled.
public struct PreviewRun: Equatable, Sendable {
    public enum Phase: Equatable, Sendable {
        case running
        case finished
        case cancelled
        /// `nil` when the command could not even start.
        case failed(exitCode: Int32?)
    }

    public let task: MoleTask
    public private(set) var phase: Phase = .running
    public private(set) var clean = CleanReport()
    public private(set) var optimize = OptimizeReport()
    public private(set) var log: [String] = []
    public private(set) var endedAt: Date?

    public init(task: MoleTask) {
        self.task = task
    }

    public mutating func consume(line: String) {
        log.append(MoleOutput.stripANSI(line))
        switch task {
        case .clean: clean.consume(line)
        case .optimize: optimize.consume(line)
        }
    }

    /// Reads the detailed list of a cleanup preview. Without it the chart uses the rows that Mole printed.
    public mutating func loadDetails() {
        guard clean.isComplete, let path = clean.detailsPath,
            let contents = try? String(contentsOfFile: path, encoding: .utf8)
        else { return }
        clean.applyDetails(contents)
    }

    /// A zero exit code is not enough: without Mole's summary the numbers would be incomplete. An optimization
    /// preview with its summary counts as finished whatever the code is, because Mole returns 1 when a single check
    /// fails, and the summary already says which.
    public mutating func end(exitCode: Int32, at date: Date = Date()) {
        guard phase == .running else { return }
        let isComplete = task == .clean ? clean.isComplete : optimize.isComplete
        phase = isComplete && (exitCode == 0 || task == .optimize) ? .finished : .failed(exitCode: exitCode)
        endedAt = date
    }

    public mutating func failToStart(_ message: String, at date: Date = Date()) {
        log.append(message)
        phase = .failed(exitCode: nil)
        endedAt = date
    }

    public mutating func cancel(at date: Date = Date()) {
        guard phase == .running else { return }
        phase = .cancelled
        endedAt = date
    }
}
