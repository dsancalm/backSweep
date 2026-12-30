import BackSweepCore
import SwiftUI

/// Bubble with the result of a preview, which fills in while Mole is still working.
struct PreviewView: View {
    static let size = CGSize(width: 400, height: 560)

    @ObservedObject var model: AppModel
    let task: MoleTask
    @State private var showsLog = false

    private var run: PreviewRun { model.previews[task] ?? PreviewRun(task: task) }

    var body: some View {
        VStack(spacing: 14) {
            BubbleHeader(
                task: task, title: task.previewTitle, status: status,
                close: model.closeBubble)
            if showsLog {
                LogView(lines: run.log)
            } else {
                ViewThatFits(in: .vertical) {
                    result
                    ScrollView { result }
                }
            }
            footer
        }
        .padding(16)
    }

    private var result: some View {
        VStack(spacing: 14) {
            failure
            if run.phase == .running || run.phase == .finished || hasFigures {
                switch task {
                case .clean: CleanResult(run: run)
                case .optimize: OptimizeResult(run: run)
                }
            }
        }
    }

    /// A preview that stopped early only shows a chart if it measured something. A zero would be false.
    private var hasFigures: Bool {
        run.clean.totalBytes > 0 || !run.optimize.steps.isEmpty
    }

    private var status: Text {
        switch run.phase {
        case .running:
            if let section = run.clean.currentSection ?? run.optimize.steps.last?.name {
                Text("Looking at \(NSLocalizedString(section, comment: ""))…")
            } else {
                Text("Starting…")
            }
        case .finished: Text("Finished at \(endTime). Nothing was changed.")
        case .cancelled: Text("Cancelled at \(endTime)")
        case .failed: Text("Failed at \(endTime)")
        }
    }

    private var endTime: String {
        (run.endedAt ?? Date()).formatted(date: .omitted, time: .shortened)
    }

    @ViewBuilder private var failure: some View {
        if case .failed(let code) = run.phase {
            VStack(alignment: .leading, spacing: 6) {
                Label("Mole could not finish the preview", systemImage: "exclamationmark.triangle.fill")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Theme.critical)
                Group {
                    if let code { Text("It ended with code \(Int(code)). The last lines it printed:") }
                    Text(verbatim: run.log.filter { !$0.isEmpty }.suffix(4).joined(separator: "\n"))
                        .font(.system(size: 11, design: .monospaced))
                        .textSelection(.enabled)
                }
                .font(.system(size: 12))
                .foregroundStyle(Theme.secondaryText)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .card()
        }
    }

    private var footer: some View {
        HStack(spacing: 8) {
            Button {
                withAnimation(Theme.reveal) { showsLog.toggle() }
            } label: {
                Label(showsLog ? "Summary" : "Full output", systemImage: showsLog ? "chart.pie" : "text.alignleft")
            }
            .buttonStyle(ActionButtonStyle())
            Spacer()
            if run.phase == .running {
                Button("Cancel") { model.cancelPreview(task) }.buttonStyle(ActionButtonStyle())
            } else {
                Button("Repeat") { model.startPreview(task) }
                    .buttonStyle(ActionButtonStyle(kind: run.hasFailed ? .primary : .secondary))
                if !run.hasFailed {
                    Button(task == .clean ? "Clean…" : "Optimize…") { model.openSession(task, replacingResult: true) }
                        .buttonStyle(ActionButtonStyle(kind: .primary))
                }
            }
        }
    }
}

private struct CleanResult: View {
    let run: PreviewRun

    var body: some View {
        if run.phase == .finished, run.clean.totalBytes == 0, run.clean.isPartial {
            EmptyResult(
                symbol: "questionmark.circle", color: Theme.warning, title: "Size unknown",
                detail: "There can be more to clean than Mole measured. The details are in the full output.")
        } else if run.phase == .finished, run.clean.foundNothing {
            EmptyResult(
                symbol: "checkmark.seal", title: "Nothing to clean",
                detail: "Mole did not find anything worth removing.")
        } else {
            BreakdownChart(report: run.clean, isRunning: run.phase == .running).card()
        }
        if run.phase == .finished, run.clean.excludesSystemCaches {
            note(
                Text("System caches are not in this total. They need your password, and a preview never asks for it."),
                symbol: "lock")
        }
        if run.phase == .finished, let names = run.clean.skippedInUse {
            note(
                Text("In use, so not in this preview: \(names). A cleanup can delete their caches too."),
                symbol: "app.badge")
        }
    }

    private func note(_ text: Text, symbol: String) -> some View {
        Label {
            text
        } icon: {
            Image(systemName: symbol)
        }
        .font(.system(size: 12))
        .foregroundStyle(Theme.secondaryText)
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct OptimizeResult: View {
    let run: PreviewRun

    private var outcomes: [(outcome: OptimizeReport.Outcome, count: Int)] {
        OptimizeReport.Outcome.allCases.compactMap { outcome in
            run.optimize.outcomes[outcome].flatMap { $0 > 0 ? (outcome, $0) : nil }
        }
    }

    var body: some View {
        if !outcomes.isEmpty { summary.card() }
        VStack(alignment: .leading, spacing: 10) {
            if run.optimize.steps.isEmpty, run.phase == .running {
                SweepIndicator(lineWidth: 3).frame(width: 40, height: 40).frame(maxWidth: .infinity).padding(40)
            } else {
                Text("What Mole checked").font(.system(size: 12)).foregroundStyle(Theme.secondaryText)
            }
            ForEach(Array(run.optimize.steps.enumerated()), id: \.offset) { _, step in
                VStack(alignment: .leading, spacing: 2) {
                    Text(verbatim: step.name).font(.system(size: 13, weight: .medium))
                    if !step.details.isEmpty {
                        Text(verbatim: step.details.joined(separator: "\n"))
                            .font(.system(size: 12))
                            .foregroundStyle(Theme.secondaryText)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .card()
    }

    private var summary: some View {
        let applied = run.optimize.outcomes[.applied] ?? 0
        return VStack(alignment: .leading, spacing: 12) {
            (applied == 1 ? Text("1 change to apply") : Text("\(applied) changes to apply"))
                .font(.system(size: 20, weight: .semibold))
            GeometryReader { geometry in
                let total = CGFloat(outcomes.reduce(0) { $0 + $1.count })
                let space = geometry.size.width - 2 * CGFloat(outcomes.count - 1)
                HStack(spacing: 2) {
                    ForEach(outcomes, id: \.outcome) { item in
                        Rectangle().fill(item.outcome.color).frame(width: space * CGFloat(item.count) / total)
                    }
                }
                .clipShape(Capsule())
            }
            .frame(height: 8)
            .accessibilityHidden(true)
            ForEach(outcomes, id: \.outcome) { item in
                HStack(spacing: 8) {
                    Image(systemName: item.outcome.symbol)
                        .foregroundStyle(item.outcome.color)
                        .frame(width: 14)
                        .accessibilityHidden(true)
                    Text(item.outcome.title)
                    Spacer()
                    Text(verbatim: "\(item.count)").monospacedDigit().foregroundStyle(Theme.secondaryText)
                }
                .font(.system(size: 12))
                .accessibilityElement(children: .combine)
            }
        }
    }
}

extension OptimizeReport.Outcome {
    fileprivate var title: LocalizedStringKey {
        switch self {
        case .applied: "Would change"
        case .unchanged: "Already fine"
        case .skipped: "Skipped"
        case .unavailable: "Not available on this Mac"
        case .attention: "Need your attention"
        case .failed: "Failed"
        }
    }

    fileprivate var symbol: String {
        switch self {
        case .applied: "arrow.triangle.2.circlepath"
        case .unchanged: "checkmark"
        case .skipped: "forward"
        case .unavailable: "minus"
        case .attention: "exclamationmark.triangle.fill"
        case .failed: "xmark.octagon.fill"
        }
    }

    fileprivate var color: Color {
        switch self {
        case .applied: Theme.accent
        case .unchanged: Theme.success
        case .skipped, .unavailable: Theme.rest
        case .attention: Theme.warning
        case .failed: Theme.critical
        }
    }
}

private struct EmptyResult: View {
    let symbol: String
    var color = Theme.success
    let title: LocalizedStringKey
    let detail: LocalizedStringKey

    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: symbol).font(.system(size: 34)).foregroundStyle(color)
            Text(title).font(.system(size: 15, weight: .semibold))
            Text(detail).font(.system(size: 12)).foregroundStyle(Theme.secondaryText).multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 48)
        .card()
    }
}

/// Everything Mole printed, for whoever wants the detail.
private struct LogView: View {
    let lines: [String]

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 2) {
                ForEach(Array(lines.enumerated()), id: \.offset) { _, line in
                    Text(verbatim: line.isEmpty ? " " : line).frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .font(.system(size: 11, design: .monospaced))
            .textSelection(.enabled)
        }
        .card(padding: 12)
        .transaction { $0.animation = nil }
    }
}
