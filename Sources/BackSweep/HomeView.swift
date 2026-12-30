import BackSweepCore
import SwiftUI

/// The menu that opens from the menu bar.
struct HomeView: View {
    @ObservedObject var model: AppModel

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            // Without Mole a command already running still has to be within reach.
            if model.mole == nil, runningTask == nil {
                MissingMoleView(model: model)
            } else {
                DiskCard(report: cleanable)
                VStack(spacing: 2) {
                    ForEach(MoleTask.allCases, id: \.self) { task in
                        MenuRow(title: task.previewTitle, action: { model.openPreview(task) }) {
                            Image(systemName: task == .clean ? "chart.pie" : "checklist").font(
                                .system(size: 13, weight: .medium))
                        } trailing: {
                            PreviewStatus(run: model.previews[task])
                        }
                        // A preview would compete with the command and be out of date when it ends.
                        .disabled(runningTask != nil)
                    }
                    Divider().padding(.vertical, 4)
                    ForEach(MoleTask.allCases, id: \.self) { task in
                        MenuRow(title: task.title, action: { model.openSession(task) }) {
                            task.icon(size: 17)
                        } trailing: {
                            SessionStatus(phase: model.session?.task == task ? model.session?.phase : nil)
                        }
                        .disabled(runningTask != nil && runningTask != task)
                    }
                }
            }
            footer
        }
        .padding(12)
        .frame(width: 332)
        .background(Theme.background)
        .onReceive(NotificationCenter.default.publisher(for: NSWindow.didBecomeKeyNotification)) { _ in
            model.findMole()
        }
    }

    private var runningTask: MoleTask? {
        model.session?.phase == .running ? model.session?.task : nil
    }

    private var cleanable: CleanReport? {
        guard let run = model.previews[.clean], run.phase == .finished, run.clean.totalBytes > 0 else { return nil }
        return run.clean
    }

    private var footer: some View {
        HStack {
            Text("backSweep is not affiliated with Mole")
                .font(.system(size: 11))
                .foregroundStyle(Theme.secondaryText)
            Spacer()
            Button("Quit") { NSApp.terminate(nil) }
                .buttonStyle(.plain)
                .font(.system(size: 12))
                .foregroundStyle(Theme.secondaryText)
                .keyboardShortcut("q")
        }
        .padding(.horizontal, 6)
    }
}

/// How full the disk is, with the part that the last preview would free.
private struct DiskCard: View {
    let report: CleanReport?
    @State private var disk = DiskSpace.current()

    var body: some View {
        if let disk {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .firstTextBaseline) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(verbatim: report?.formattedTotal ?? disk.free.formattedSize)
                            .font(.system(size: 26, weight: .semibold))
                        (report == nil ? Text("free on this Mac") : Text("ready to clean"))
                            .font(.system(size: 12))
                            .foregroundStyle(Theme.secondaryText)
                    }
                    Spacer()
                    if report != nil {
                        Text("\(disk.free.formattedSize) free")
                            .font(.system(size: 12))
                            .foregroundStyle(Theme.secondaryText)
                    }
                }
                GeometryReader { geometry in
                    let freed = min(report?.totalBytes ?? 0, disk.used)
                    HStack(spacing: 2) {
                        Rectangle().fill(Theme.rest).frame(width: width(disk.used - freed, in: geometry, of: disk))
                        if freed > 0 {
                            Rectangle().fill(Theme.sweep)
                                .frame(width: max(3, width(freed, in: geometry, of: disk)))
                        }
                        Rectangle().fill(Theme.track)
                    }
                    .clipShape(Capsule())
                }
                .frame(height: 8)
            }
            .card()
            .accessibilityElement(children: .combine)
            .onReceive(NotificationCenter.default.publisher(for: NSWindow.didBecomeKeyNotification)) { _ in
                self.disk = DiskSpace.current()
            }
        }
    }

    private func width(_ bytes: Int64, in geometry: GeometryProxy, of disk: DiskSpace) -> CGFloat {
        geometry.size.width * CGFloat(bytes) / CGFloat(disk.total)
    }
}

private struct DiskSpace {
    let total: Int64
    let free: Int64
    var used: Int64 { total - free }

    static func current() -> DiskSpace? {
        let keys: Set<URLResourceKey> = [.volumeTotalCapacityKey, .volumeAvailableCapacityForImportantUsageKey]
        guard let values = try? FileManager.default.homeDirectoryForCurrentUser.resourceValues(forKeys: keys),
            let total = values.volumeTotalCapacity, total > 0,
            let free = values.volumeAvailableCapacityForImportantUsage
        else { return nil }
        return DiskSpace(total: Int64(total), free: min(free, Int64(total)))
    }
}

private struct MenuRow<Icon: View, Trailing: View>: View {
    let title: LocalizedStringKey
    let action: () -> Void
    @ViewBuilder let icon: Icon
    @ViewBuilder let trailing: Trailing

    @Environment(\.isEnabled) private var isEnabled
    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                icon.frame(width: 20).accessibilityHidden(true)
                Text(title).font(.system(size: 13, weight: .medium)).lineLimit(1).layoutPriority(1)
                Spacer(minLength: 0)
                trailing.font(.system(size: 12)).foregroundStyle(Theme.secondaryText)
            }
            .padding(.horizontal, 10)
            .frame(height: 36)
            .background(isHovered ? Theme.hover : .clear, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .opacity(isEnabled ? 1 : 0.4)
        .onHover { isHovered = $0 && isEnabled }
        .animation(.easeOut(duration: 0.15), value: isHovered)
    }
}

private struct PreviewStatus: View {
    let run: PreviewRun?

    var body: some View {
        switch run?.phase {
        case nil, .cancelled:
            Image(systemName: "chevron.right").font(.system(size: 10, weight: .semibold))
        case .running:
            RunningLabel()
        case .failed:
            FailedLabel()
        case .finished:
            HStack(spacing: 5) {
                if let run { summary(of: run) }
                Image(systemName: "checkmark.circle.fill").foregroundStyle(Theme.success)
            }
        }
    }

    private func summary(of run: PreviewRun) -> Text {
        switch run.task {
        case .clean where run.clean.totalBytes == 0 && run.clean.isPartial: Text("Size unknown")
        case .clean: Text(verbatim: run.clean.formattedTotal)
        case .optimize where run.optimize.outcomes[.applied] == 1: Text("1 change")
        case .optimize: Text("\(run.optimize.outcomes[.applied] ?? 0) changes")
        }
    }
}

private struct SessionStatus: View {
    let phase: LiveSession.Phase?

    var body: some View {
        switch phase {
        case nil, .ready:
            Image(systemName: "chevron.right").font(.system(size: 10, weight: .semibold))
        case .running:
            RunningLabel()
        case .finished(.completed):
            HStack(spacing: 5) {
                Text("Finished")
                Image(systemName: "checkmark.circle.fill").foregroundStyle(Theme.success)
            }
        case .finished(.stopped):
            Text("Stopped")
        case .finished(.failed), .failed:
            FailedLabel()
        }
    }
}

private struct RunningLabel: View {
    var body: some View {
        HStack(spacing: 6) {
            Text("Running")
            SweepIndicator().frame(width: 12, height: 12)
        }
    }
}

private struct FailedLabel: View {
    var body: some View {
        Label("Failed", systemImage: "exclamationmark.triangle.fill").foregroundStyle(Theme.critical)
    }
}

private struct MissingMoleView: View {
    @ObservedObject var model: AppModel
    @State private var isCopied = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("Mole is not installed", systemImage: "shippingbox")
                .font(.system(size: 14, weight: .semibold))
            Text(
                "backSweep uses the mo command that you install with Homebrew. Copy this line, paste it in Terminal and come back."
            )
            .font(.system(size: 12))
            .foregroundStyle(Theme.secondaryText)
            .fixedSize(horizontal: false, vertical: true)
            HStack {
                Text(verbatim: MoleLocator.installCommand)
                    .font(.system(size: 12, design: .monospaced))
                    .textSelection(.enabled)
                Spacer()
                Button(action: copy) {
                    Label(isCopied ? "Copied" : "Copy", systemImage: isCopied ? "checkmark" : "doc.on.doc")
                }
                .buttonStyle(ActionButtonStyle(kind: .primary))
            }
            Button("Check again") { model.findMole() }.buttonStyle(ActionButtonStyle())
        }
        .card()
    }

    private func copy() {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(MoleLocator.installCommand, forType: .string)
        isCopied = true
    }
}
