#if canImport(Darwin)
    import Darwin
    import Foundation

    /// Runs a command attached to a real terminal, so `sudo` can ask for the password there.
    /// What the user types goes straight to the command: it is never stored or logged.
    public final class PseudoTerminal: @unchecked Sendable {
        public struct LaunchError: LocalizedError {
            let code: Int32
            public var errorDescription: String? { String(cString: strerror(code)) }
        }

        /// Only touched from `queue`.
        private final class Status {
            var hasExited = false
            var isClosed = false
        }

        private let queue = DispatchQueue(label: "backSweep.terminal")
        private let status = Status()
        private let master: Int32
        private let pid: pid_t
        private let readSource: DispatchSourceRead
        private let exitSource: DispatchSourceProcess

        /// Both callbacks arrive on a private queue. `onExit` is always the last one.
        public init(
            executable: URL, arguments: [String], environment: [String: String], columns: Int, rows: Int,
            onOutput: @escaping @Sendable (Data) -> Void, onExit: @escaping @Sendable (Int32) -> Void
        ) throws {
            // After the fork only async-signal-safe calls are allowed, so the C strings are ready before it.
            let path = strdup(executable.path)
            let home = strdup(FileManager.default.homeDirectoryForCurrentUser.path)
            var argv = ([executable.path] + arguments).map { strdup($0) } + [nil]
            var envp = environment.map { strdup("\($0.key)=\($0.value)") } + [nil]
            defer {
                free(path)
                free(home)
                for argument in argv { free(argument) }
                for variable in envp { free(variable) }
            }

            var size = winsize(ws_row: UInt16(rows), ws_col: UInt16(columns), ws_xpixel: 0, ws_ypixel: 0)
            var descriptor: Int32 = -1
            let child = forkpty(&descriptor, nil, nil, &size)
            if child == 0 {
                // Delete removes a whole letter and not one byte, or an accent would leave a trace in the password.
                var settings = termios()
                if tcgetattr(0, &settings) == 0 {
                    settings.c_iflag |= tcflag_t(IUTF8)
                    tcsetattr(0, TCSANOW, &settings)
                }
                for inherited in Int32(3)..<256 { close(inherited) }
                chdir(home)
                execve(path, &argv, &envp)
                _exit(127)
            }
            guard child > 0 else { throw LaunchError(code: errno) }

            master = descriptor
            pid = child
            _ = fcntl(master, F_SETFD, FD_CLOEXEC)
            _ = fcntl(master, F_SETFL, fcntl(master, F_GETFL) | O_NONBLOCK)

            readSource = DispatchSource.makeReadSource(fileDescriptor: master, queue: queue)
            exitSource = DispatchSource.makeProcessSource(identifier: pid, eventMask: .exit, queue: queue)
            readSource.setEventHandler { [master, readSource] in
                if !Self.drain(master, onOutput) { readSource.cancel() }
            }
            // Closing the terminal also hangs up whatever is still running in it.
            readSource.setCancelHandler { [master, status] in
                status.isClosed = true
                close(master)
            }
            exitSource.setEventHandler { [master, pid, status, readSource, exitSource] in
                if !status.isClosed { _ = Self.drain(master, onOutput) }
                var result: Int32 = 0
                waitpid(pid, &result, 0)
                status.hasExited = true
                readSource.cancel()
                exitSource.cancel()
                let signal = result & 0x7F
                onExit(signal == 0 ? (result >> 8) & 0xFF : 128 + signal)
            }
            readSource.resume()
            exitSource.resume()
        }

        deinit {
            readSource.cancel()
        }

        public func send(_ data: Data) {
            queue.async { [master, status] in
                guard !status.isClosed, !status.hasExited else { return }
                data.withUnsafeBytes { _ = write(master, $0.baseAddress, $0.count) }
            }
        }

        /// The same as pressing Control-C: Mole stops in order and prints its summary.
        /// The key reaches only the group of processes in front. Mole lends the terminal to some of its steps, and would
        /// go on with the next one. Others run in a group of their own, and Mole would wait for them. So the rest of the
        /// groups get the signal too, with Mole always the first.
        public func interrupt() {
            queue.async { [master, pid, status] in
                guard !status.isClosed, !status.hasExited else { return }
                let front = tcgetpgrp(master)
                let others = Self.groups(inSession: pid).subtracting([pid, front])
                if front != pid { kill(-pid, SIGINT) }
                var controlC: UInt8 = 0x03
                _ = write(master, &controlC, 1)
                for group in others { kill(-group, SIGINT) }
            }
        }

        private static func groups(inSession session: pid_t) -> Set<pid_t> {
            // Some room for the processes that start between the two calls.
            var processes = [pid_t](repeating: 0, count: Int(proc_listallpids(nil, 0)) + 64)
            let count = proc_listallpids(&processes, Int32(processes.count * MemoryLayout<pid_t>.stride))
            // A process that has just ended has no group, and -1 or 0 would reach other programs.
            return Set(processes.prefix(Int(max(count, 0))).filter { $0 > 0 && getsid($0) == session }.map(getpgid))
                .filter { $0 > 1 }
        }

        /// False while the command hides what is typed, as `sudo` does with the password.
        public var echoesInput: Bool {
            queue.sync {
                var settings = termios()
                guard !status.isClosed, tcgetattr(master, &settings) == 0 else { return true }
                return settings.c_lflag & tcflag_t(ECHO) != 0
            }
        }

        /// Reads all the output available now. Returns false once the terminal is closed.
        private static func drain(_ descriptor: Int32, _ onOutput: (Data) -> Void) -> Bool {
            var buffer = [UInt8](repeating: 0, count: 16_384)
            while true {
                let count = read(descriptor, &buffer, buffer.count)
                if count > 0 {
                    onOutput(Data(buffer[..<count]))
                } else if count < 0, errno == EINTR {
                    continue
                } else {
                    return count < 0 && errno == EAGAIN
                }
            }
        }
    }
#endif
