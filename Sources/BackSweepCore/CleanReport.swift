import Foundation

/// What `mo clean --dry-run` says it would remove, filled in line by line while the command runs.
public struct CleanReport: Equatable, Sendable {
    public struct Item: Equatable, Sendable {
        public let label: String
        public let bytes: Int64
    }

    public struct Category: Equatable, Sendable {
        public let name: String
        public internal(set) var items: [Item] = []

        public var bytes: Int64 { items.reduce(0) { $0 + $1.bytes } }
    }

    public private(set) var categories: [Category] = []
    /// Section Mole is scanning. It is also the last one once the command ends.
    public private(set) var currentSection: String?
    /// Mole could not measure everything, so the total is a minimum.
    public private(set) var isPartial = false
    /// System caches need administrator access, and a preview never asks for it.
    public private(set) var excludesSystemCaches = false
    /// Mole printed the summary of a finished preview.
    public private(set) var isComplete = false

    private var announcedTotal: Int64?

    public init() {}

    /// Mole's own total when it has printed one. It discounts paths counted twice, so it wins over the sum of rows.
    public var totalBytes: Int64 { announcedTotal ?? categories.reduce(0) { $0 + $1.bytes } }

    public mutating func consume(_ rawLine: String) {
        let line = MoleOutput.stripANSI(rawLine)
        if let section = MoleOutput.heading(in: line) {
            currentSection = section
            categories.append(Category(name: section))
        } else if line.hasPrefix("  ○ ") {
            appendItem(String(line.dropFirst(4)))
        } else if line.contains("System caches need sudo") {
            excludesSystemCaches = true
        } else if line.hasPrefix("Dry run complete") {
            isComplete = true
        } else if let range = line.range(of: "Potential space: ") {
            let value = line[range.upperBound...].prefix { $0 != " " }
            isPartial = value.hasSuffix("+")
            announcedTotal = MoleOutput.lastSize(in: String(value.filter { $0 != "+" }))
        }
    }

    private mutating func appendItem(_ text: String) {
        guard !categories.isEmpty, let bytes = MoleOutput.lastSize(in: text), bytes > 0 else { return }
        let label =
            text.range(of: " · ", options: .backwards).map { text[..<$0.lowerBound] }
            ?? text.prefix { $0 != "," }
        categories[categories.count - 1].items.append(Item(label: String(label), bytes: bytes))
    }
}
