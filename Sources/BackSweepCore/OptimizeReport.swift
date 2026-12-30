import Foundation

/// What `mo optimize --dry-run` says it would do.
public struct OptimizeReport: Equatable, Sendable {
    public struct Step: Equatable, Sendable {
        public let name: String
        public internal(set) var details: [String] = []
    }

    public enum Outcome: String, CaseIterable, Sendable {
        case applied
        case unchanged
        case skipped
        case unavailable
        case attention = "need attention"
        case failed
    }

    public private(set) var steps: [Step] = []
    public private(set) var outcomes: [Outcome: Int] = [:]
    public private(set) var isComplete = false

    public init() {}

    public mutating func consume(_ rawLine: String) {
        let line = MoleOutput.stripANSI(rawLine)
        if let name = MoleOutput.heading(in: line) {
            steps.append(Step(name: name))
        } else if line.hasPrefix("Dry Run Complete") {
            isComplete = true
        } else if isComplete {
            consumeSummary(line)
        } else if line.hasPrefix("  "), !steps.isEmpty {
            let detail = line.drop { !$0.isLetter && !$0.isNumber }
            if !detail.isEmpty { steps[steps.count - 1].details.append(String(detail)) }
        }
    }

    /// "Would apply 12 optimizations" and "5 unchanged | 1 skipped".
    private mutating func consumeSummary(_ line: String) {
        if line.hasPrefix("Would apply") {
            outcomes[.applied] = MoleOutput.firstInteger(in: line)
            return
        }
        for part in line.components(separatedBy: " | ") {
            for outcome in Outcome.allCases where part.hasSuffix(" " + outcome.rawValue) {
                outcomes[outcome] = MoleOutput.firstInteger(in: part)
            }
        }
    }
}
