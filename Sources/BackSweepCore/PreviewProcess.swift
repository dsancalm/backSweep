import Foundation

/// Runs a `--dry-run` command in the background and streams what it prints.
public final class PreviewProcess: @unchecked Sendable {
    public enum Event: Equatable, Sendable {
        case line(String)
        case exited(Int32)
    }

    private let process = Process()

    /// Takes a task and not a list of arguments, so nothing but a preview can run without a window.
    public init(executable: URL, task: MoleTask, environment: [String: String] = MoleEnvironment.preview()) {
        process.executableURL = executable
        process.arguments = task.previewArguments
        process.environment = environment
        process.currentDirectoryURL = FileManager.default.homeDirectoryForCurrentUser
        process.standardInput = FileHandle.nullDevice
    }

    /// The stream ends after `.exited`.
    public func start() throws -> AsyncStream<Event> {
        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = pipe

        let (stream, continuation) = AsyncStream.makeStream(of: Event.self)
        let endOfOutput = DispatchSemaphore(value: 0)
        process.terminationHandler = { process in
            // A helper that outlives Mole could keep the pipe open, so the wait has a limit.
            _ = endOfOutput.wait(timeout: .now() + 2)
            continuation.yield(.exited(process.terminationStatus))
            continuation.finish()
        }
        try process.run()

        let reader = pipe.fileHandleForReading
        Thread.detachNewThread {
            var buffer = LineBuffer()
            while true {
                let data = reader.availableData
                if data.isEmpty { break }
                for line in buffer.append(data) { continuation.yield(.line(line)) }
            }
            if let line = buffer.flush() { continuation.yield(.line(line)) }
            endOfOutput.signal()
        }
        return stream
    }

    /// Stops Mole and everything it started. The signal goes to the process group because Mole works through
    /// child shells, and a shell does not pass the signal on.
    public func cancel() {
        guard process.isRunning else { return }
        signalGroup(SIGTERM)
        DispatchQueue.global().asyncAfter(deadline: .now() + 3) { [self] in
            if process.isRunning { signalGroup(SIGKILL) }
        }
    }

    private func signalGroup(_ signal: Int32) {
        let pid = process.processIdentifier
        kill(getpgid(pid) == pid ? -pid : pid, signal)
    }
}
