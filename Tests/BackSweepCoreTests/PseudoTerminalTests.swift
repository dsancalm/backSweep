#if canImport(Darwin)
    import XCTest

    @testable import BackSweepCore

    final class PseudoTerminalTests: XCTestCase {
        private final class Output: @unchecked Sendable {
            private let lock = NSLock()
            private var data = Data()
            func append(_ new: Data) { lock.withLock { data.append(new) } }
            var text: String { lock.withLock { String(decoding: data, as: UTF8.self) } }
        }

        private func run(
            _ script: String, during: (PseudoTerminal, Output) throws -> Void = { _, _ in }
        ) throws -> (text: String, exitCode: Int32) {
            let output = Output()
            let ended = expectation(description: "exit")
            nonisolated(unsafe) var exitCode: Int32 = -1
            let terminal = try PseudoTerminal(
                executable: URL(fileURLWithPath: "/bin/bash"), arguments: ["-c", script],
                environment: MoleEnvironment.live(), columns: 80, rows: 24,
                onOutput: { output.append($0) },
                onExit: {
                    exitCode = $0
                    ended.fulfill()
                })
            try during(terminal, output)
            wait(for: [ended], timeout: 10)
            return (output.text, exitCode)
        }

        private func wait(until condition: () -> Bool) {
            let limit = Date().addingTimeInterval(5)
            while !condition(), Date() < limit { usleep(20_000) }
            XCTAssertTrue(condition())
        }

        func testMoleSeesARealTerminalOfTheRightSize() throws {
            // Without /dev/tty, sudo cannot ask for the password.
            let result = try run("[ -t 0 ] && [ -t 1 ] && : < /dev/tty && tput cols; exit 7")
            XCTAssertEqual(result.text.trimmingCharacters(in: .whitespacesAndNewlines), "80")
            XCTAssertEqual(result.exitCode, 7)
        }

        func testAPasswordReachesTheCommandButIsNeverShown() throws {
            let result = try run("printf 'Password: '; read -rs p; echo; [ \"$p\" = hunter2 ] && echo granted") {
                terminal, output in
                wait { output.text.contains("Password: ") && !terminal.echoesInput }
                terminal.send(Data("hunter2\r".utf8))
            }
            XCTAssertTrue(result.text.contains("granted"))
            XCTAssertFalse(result.text.contains("hunter2"))
        }

        func testDeleteRemovesAWholeAccentedLetterFromAPassword() throws {
            let result = try run("printf 'Password: '; read -rs p; echo; [ \"$p\" = hunter2 ] && echo granted") {
                terminal, output in
                wait { output.text.contains("Password: ") && !terminal.echoesInput }
                terminal.send(Data("é\u{7F}hunter2\r".utf8))
            }
            XCTAssertTrue(result.text.contains("granted"))
        }

        func testInterruptBehavesLikeControlC() throws {
            let result = try run("trap 'echo stopped; exit 130' INT; echo ready; while :; do sleep 0.1; done") {
                terminal, output in
                wait { output.text.contains("ready") }
                terminal.interrupt()
            }
            XCTAssertTrue(result.text.contains("stopped"))
            XCTAssertEqual(result.exitCode, 130)
        }

        func testInterruptStopsMoleAndNotOnlyTheStepThatHasTheTerminal() throws {
            // With `set -m` bash lends the terminal to each step, as Mole does with the ones that have a time limit.
            let step = "(trap 'echo step stopped; exit 1' INT; echo ready; while :; do sleep 0.1; done)"
            let result = try run("set -m; trap 'echo all stopped; exit 130' INT; \(step); echo next step") {
                terminal, output in
                wait { output.text.contains("ready") }
                terminal.interrupt()
            }
            XCTAssertTrue(result.text.contains("all stopped"))
            XCTAssertFalse(result.text.contains("next step"))
            XCTAssertEqual(result.exitCode, 130)
        }

        func testInterruptStopsAStepThatRunsInItsOwnGroup() throws {
            // What `timeout` of coreutils does when Mole finds it. Bash runs its trap only when the step is over.
            let step = "perl -e 'setpgrp(0, 0); $| = 1; print qq(ready\\n); exec qw(sleep 20)'"
            let result = try run("trap 'echo all stopped; exit 130' INT; \(step); echo next step") {
                terminal, output in
                wait { output.text.contains("ready") }
                terminal.interrupt()
            }
            XCTAssertTrue(result.text.contains("all stopped"))
            XCTAssertFalse(result.text.contains("next step"))
            XCTAssertEqual(result.exitCode, 130)
        }

        func testAllTheOutputArrivesBeforeTheExit() throws {
            let result = try run("seq 1 5000")
            XCTAssertTrue(result.text.hasSuffix("5000\r\n"))
        }

        func testAMissingExecutableEndsWithTheShellConvention() throws {
            let ended = expectation(description: "exit")
            let terminal = try PseudoTerminal(
                executable: URL(fileURLWithPath: "/missing/mo"), arguments: [], environment: [:], columns: 80,
                rows: 24, onOutput: { _ in },
                onExit: {
                    XCTAssertEqual($0, 127)
                    ended.fulfill()
                })
            wait(for: [ended], timeout: 5)
            withExtendedLifetime(terminal) {}
        }
    }
#endif
