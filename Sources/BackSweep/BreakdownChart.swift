import BackSweepCore
import SwiftUI

/// How much would be cleaned and where. The user picks the shape, the grouping and the smallest part to show.
struct BreakdownChart: View {
    let report: CleanReport
    let isRunning: Bool

    @AppStorage("chartStyle") private var style = ChartStyle.ring
    @AppStorage("chartGrouping") private var grouping = ChartGrouping.category
    @AppStorage("chartMinimumBytes") private var minimumBytes = 0
    @State private var highlighted: Int?

    private static let minimumChoices = [0, 10_000_000, 100_000_000, 1_000_000_000]

    var body: some View {
        let breakdown = Breakdown(report: report, grouping: grouping, minimumBytes: Int64(minimumBytes))
        VStack(spacing: 16) {
            controls
            switch style {
            case .ring:
                RingChart(
                    breakdown: breakdown, total: total, isMeasuring: isMeasuring,
                    isRunning: isRunning, highlighted: $highlighted
                )
                .frame(width: 168, height: 168)
            case .bars:
                VStack(spacing: 2) {
                    if isMeasuring {
                        Text(verbatim: "…").font(.system(size: 34, weight: .semibold))
                    } else {
                        total.font(.system(size: 34, weight: .semibold))
                    }
                    Text(isMeasuring ? "measuring…" : "can be cleaned").font(.system(size: 12)).foregroundStyle(
                        Theme.secondaryText)
                }
            }
            legend(breakdown)
        }
        .animation(Theme.reveal, value: breakdown)
        .animation(Theme.reveal, value: style)
    }

    private var isMeasuring: Bool { isRunning && report.totalBytes == 0 }

    private var total: Text {
        Text(verbatim: report.formattedTotal)
    }

    private var controls: some View {
        HStack(spacing: 8) {
            Picker("Chart", selection: $style) {
                Image(systemName: "chart.pie").tag(ChartStyle.ring).accessibilityLabel(Text("Ring"))
                Image(systemName: "chart.bar.xaxis").tag(ChartStyle.bars).accessibilityLabel(Text("Bars"))
            }
            .fixedSize()
            Spacer(minLength: 0)
            Picker("Group by", selection: $grouping) {
                Text("Category").tag(ChartGrouping.category)
                Text("Folder").tag(ChartGrouping.folder)
            }
            Picker("Smallest size", selection: $minimumBytes) {
                ForEach(Self.minimumChoices, id: \.self) { bytes in
                    (bytes == 0 ? Text("All sizes") : Text("From \(Int64(bytes).formattedSize)")).tag(bytes)
                }
            }
            .pickerStyle(.menu)
            .frame(width: 116, alignment: .trailing)
        }
        .pickerStyle(.segmented)
        .labelsHidden()
        .controlSize(.small)
    }

    private func legend(_ breakdown: Breakdown) -> some View {
        VStack(spacing: style == .bars ? 10 : 2) {
            ForEach(breakdown.slices) { slice in
                VStack(spacing: 5) {
                    HStack(spacing: 8) {
                        if style == .ring {
                            Circle().fill(Theme.series(slice.id)).frame(width: 8, height: 8)
                        }
                        name(of: slice).lineLimit(1).truncationMode(.middle)
                        Spacer(minLength: 12)
                        Text(verbatim: slice.bytes.formattedSize)
                            .monospacedDigit()
                            .foregroundStyle(Theme.secondaryText)
                    }
                    if style == .bars { bar(slice, largest: breakdown.slices.map(\.bytes).max() ?? 1) }
                }
                .font(.system(size: 12))
                .padding(.horizontal, 8)
                .padding(.vertical, style == .bars ? 0 : 5)
                .background(
                    highlighted == slice.id && style == .ring ? Theme.hover : .clear,
                    in: RoundedRectangle(cornerRadius: 6, style: .continuous)
                )
                .contentShape(Rectangle())
                .onHover { highlighted = $0 ? slice.id : nil }
                .accessibilityElement(children: .combine)
            }
        }
    }

    private func bar(_ slice: Breakdown.Slice, largest: Int64) -> some View {
        GeometryReader { geometry in
            Capsule().fill(slice.name == nil ? AnyShapeStyle(Theme.rest) : AnyShapeStyle(Theme.sweep))
                .frame(width: max(4, geometry.size.width * CGFloat(slice.bytes) / CGFloat(largest)))
        }
        .frame(height: 6)
    }
}

/// Mole's section names are translated; folders are shown as they are.
private func name(of slice: Breakdown.Slice) -> Text {
    guard let name = slice.name else { return Text("Other") }
    return Text(LocalizedStringKey(name.replacingOccurrences(of: "%", with: "%%")))
}

private struct RingChart: View {
    let breakdown: Breakdown
    let total: Text
    let isMeasuring: Bool
    let isRunning: Bool
    @Binding var highlighted: Int?

    private static let lineWidth: CGFloat = 16

    var body: some View {
        ZStack {
            Circle().strokeBorder(Theme.track, lineWidth: Self.lineWidth)
                .opacity(breakdown.slices.isEmpty ? 1 : 0)
            ForEach(arcs, id: \.slice.id) { arc in
                Circle()
                    .inset(by: Self.lineWidth / 2)
                    .trim(from: arc.start, to: arc.end)
                    .stroke(Theme.series(arc.slice.id), lineWidth: Self.lineWidth)
                    .rotationEffect(.degrees(-90))
                    .opacity(highlighted == nil || highlighted == arc.slice.id ? 1 : 0.3)
            }
            if isRunning {
                SweepIndicator(lineWidth: 2).padding(Self.lineWidth + 6)
            }
            center.padding(.horizontal, Self.lineWidth + 14)
        }
        .contentShape(Circle())
        .onContinuousHover { phase in
            switch phase {
            case .active(let point): highlighted = slice(at: point)
            case .ended: highlighted = nil
            }
        }
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder private var center: some View {
        let active = breakdown.slices.first { $0.id == highlighted }
        VStack(spacing: 2) {
            if isMeasuring {
                Text("measuring…").font(.system(size: 12)).foregroundStyle(Theme.secondaryText)
            } else {
                (active.map { Text(verbatim: $0.bytes.formattedSize) } ?? total)
                    .font(.system(size: 24, weight: .semibold))
                    .minimumScaleFactor(0.6)
                (active.map(name(of:)) ?? Text("can be cleaned"))
                    .font(.system(size: 11))
                    .foregroundStyle(Theme.secondaryText)
            }
        }
        .lineLimit(1)
        .animation(nil, value: highlighted)
    }

    private var arcs: [(slice: Breakdown.Slice, start: CGFloat, end: CGFloat)] {
        let total = CGFloat(max(breakdown.totalBytes, 1))
        // Two points of space between neighbors, measured on the middle of the line.
        let gap: CGFloat = breakdown.slices.count > 1 ? 2 / (.pi * 152) : 0
        var start: CGFloat = 0
        return breakdown.slices.map { slice in
            let end = start + CGFloat(slice.bytes) / total
            defer { start = end }
            return (slice, start + gap / 2, max(start + gap / 2 + 0.002, end - gap / 2))
        }
    }

    private func slice(at point: CGPoint) -> Int? {
        let center = CGPoint(x: 84, y: 84)
        let distance = hypot(point.x - center.x, point.y - center.y)
        guard distance > 84 - Self.lineWidth - 6, distance <= 84 else { return nil }
        let turn = (atan2(point.x - center.x, center.y - point.y) / (2 * .pi) + 1).truncatingRemainder(dividingBy: 1)
        return arcs.first { turn >= $0.start && turn <= $0.end }?.slice.id
    }
}

extension CleanReport {
    /// As Mole writes it, with a plus sign when it is a minimum.
    var formattedTotal: String { totalBytes.formattedSize + (isPartial ? "+" : "") }
}
