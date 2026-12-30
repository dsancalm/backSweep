import Foundation

/// What `mo clean --dry-run` says it would remove, filled in line by line while the command runs.
public struct CleanReport: Equatable, Sendable {
    public struct Item: Equatable, Sendable {
        public let label: String
        public let bytes: Int64
    }

    public struct Category: Equatable, Sendable {
        public let name: String
        /// Rows with a size, as Mole prints them.
        public internal(set) var items: [Item] = []
        /// Size according to the detailed list, which also counts the rows that Mole prints without one.
        var measuredBytes: Int64?

        public var bytes: Int64 { measuredBytes ?? items.reduce(0) { $0 + $1.bytes } }
    }

    public private(set) var categories: [Category] = []
    /// Section Mole is scanning. It is also the last one once the command ends.
    public private(set) var currentSection: String?
    /// The total is a minimum: Mole says so with a "+", another tool deletes part of it, such as
    /// "npm cache · would clean", or Mole skipped something that a cleanup can include.
    public var isPartial: Bool { isAnnouncedTotalPartial || hasRowOutsideTotal || skippedInUse != nil }
    /// Names of what Mole left out because it was in use: "Xcode, Notion".
    public private(set) var skippedInUse: String?
    /// System caches need administrator access, and a preview never asks for it.
    public private(set) var excludesSystemCaches = false
    /// Mole printed the summary of a finished preview.
    public private(set) var isComplete = false
    /// File where Mole leaves every path with its size.
    public private(set) var detailsPath: String?
    /// Folders of the detailed list. Empty until Mole finishes.
    public private(set) var folders: [Item] = []

    private var announcedTotal: Int64?
    private var isAnnouncedTotalPartial = false
    private var hasRowOutsideTotal = false

    public init() {}

    /// Mole's own total when it has printed one. It discounts paths counted twice, so it wins over the sum of rows.
    public var totalBytes: Int64 { announcedTotal ?? categories.reduce(0) { $0 + $1.bytes } }

    /// Something that Mole found and could not measure is not an empty result.
    public var foundNothing: Bool { totalBytes == 0 && !isPartial }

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
            isAnnouncedTotalPartial = value.hasSuffix("+")
            announcedTotal = MoleOutput.lastSize(in: String(value.filter { $0 != "+" }))
        } else if let range = line.range(of: "Skipped in this preview · ") {
            skippedInUse = String(line[range.upperBound...])
        } else if let range = line.range(of: "Detailed file list: ") {
            detailsPath = String(line[range.upperBound...])
        }
    }

    /// Takes the size of each category and folder from the detailed list, which is exact. The printed rows are not:
    /// some have no size and some repeat what another row already counted.
    ///
    ///     === Browsers ===
    ///     /Users/me/Library/Caches/Arc  # 1.2GB, 3 items
    ///     /Users/me/Library/Caches/Arc/Code  # 1.0GB, counted under /Users/me/Library/Caches/Arc
    public mutating func applyDetails(_ contents: String) {
        var sizes: [String: Int64] = [:]
        var folderSizes: [String: Int64] = [:]
        var section: String?
        for line in contents.split(separator: "\n") {
            if line.hasPrefix("=== "), line.hasSuffix(" ===") {
                section = String(line.dropFirst(4).dropLast(4))
            } else if let section, let mark = line.range(of: "  # ", options: .backwards) {
                let note = line[mark.upperBound...].split(separator: ",")
                guard !note.dropFirst().contains(where: { $0.hasPrefix(" counted under ") }),
                    let size = note.first, let bytes = MoleOutput.lastSize(in: String(size))
                else { continue }
                sizes[section, default: 0] += bytes
                folderSizes[Self.folder(of: line[..<mark.lowerBound]), default: 0] += bytes
            }
        }
        // An empty list, or one that Mole writes in another way, must not erase what the rows said.
        guard !sizes.isEmpty else { return }
        for index in categories.indices { categories[index].measuredBytes = sizes[categories[index].name] ?? 0 }
        folders = folderSizes.map { Item(label: $0.key, bytes: $0.value) }
    }

    /// Short name of the folder that explains a path: "Caches/bazel" for anything inside `~/Library/Caches/bazel`,
    /// and the folder that contains it for the rest.
    private static func folder(of path: Substring) -> String {
        let parts = path.split(separator: "/")
        let containers: Set<Substring> = ["Caches", "Logs", "Containers", "Group Containers", "Application Support"]
        if let index = parts.firstIndex(where: containers.contains), index + 1 < parts.count {
            return parts[index...(index + 1)].joined(separator: "/")
        }
        return parts.dropLast().suffix(2).joined(separator: "/")
    }

    private mutating func appendItem(_ text: String) {
        if Self.isOutsideTotal(text) { hasRowOutsideTotal = true }
        guard let bytes = MoleOutput.lastSize(in: text), !categories.isEmpty, bytes > 0 else { return }
        let label =
            text.range(of: " · ", options: .backwards).map { text[..<$0.lowerBound] }
            ?? text.prefix { $0 != "," }
        categories[categories.count - 1].items.append(Item(label: String(label), bytes: bytes))
    }

    /// Mole leaves out of its total what npm, Docker, Tart or Homebrew delete on their own, even when it prints their
    /// size. Any other row is in the total, also those with no size, such as "Trash · would empty, 5 items".
    private static func isOutsideTotal(_ row: String) -> Bool {
        row.hasSuffix(" would clean") || row.hasPrefix("Homebrew cleanup · ")
            || [" would prune", " would cleanup"].contains(where: row.contains)
    }
}
