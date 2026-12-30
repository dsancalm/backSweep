import Foundation

public enum ChartStyle: String, CaseIterable, Sendable { case ring, bars }
public enum ChartGrouping: String, CaseIterable, Sendable { case category, folder }

/// Parts of the cleanup preview chart, largest first.
public struct Breakdown: Equatable, Sendable {
    public struct Slice: Equatable, Identifiable, Sendable {
        public let id: Int
        /// `nil` for the slice that groups everything too small to show.
        public let name: String?
        public let bytes: Int64
    }

    /// More parts than this are hard to tell apart by color.
    public static let maximumNamedSlices = 6

    public let slices: [Slice]
    public var totalBytes: Int64 { slices.reduce(0) { $0 + $1.bytes } }

    /// A slice keeps its `id`, and so its color, when `minimumBytes` changes.
    public init(report: CleanReport, grouping: ChartGrouping, minimumBytes: Int64) {
        let parts: [(name: String, bytes: Int64)]
        switch grouping {
        case .category: parts = report.categories.map { ($0.name, $0.bytes) }
        case .folder:
            // While Mole is still working there is no list of folders yet, only the rows it prints.
            let items = report.folders.isEmpty ? report.categories.flatMap(\.items) : report.folders
            parts = items.map { ($0.label, $0.bytes) }
        }

        let ranked = parts.filter { $0.bytes > 0 }.sorted { ($1.bytes, $0.name) < ($0.bytes, $1.name) }
        let named = ranked.prefix(Self.maximumNamedSlices).filter { $0.bytes >= minimumBytes }
        let rest = ranked.dropFirst(named.count).reduce(0) { $0 + $1.bytes }

        var slices = named.enumerated().map { Slice(id: $0.offset, name: $0.element.name, bytes: $0.element.bytes) }
        if rest > 0 { slices.append(Slice(id: Self.maximumNamedSlices, name: nil, bytes: rest)) }
        self.slices = slices
    }
}
