import BackSweepCore
import SwiftUI

@MainActor
final class AppModel: ObservableObject {
    @Published private(set) var mole: URL?
    @Published private(set) var previews: [MoleTask: PreviewRun] = [:]
    @Published private(set) var session: LiveSession?

    let icon = StatusIcon()

    private let locator = MoleLocator()
    private let bubble = BubbleController()
    private var processes: [MoleTask: PreviewProcess] = [:]
    private var showsSession = false

    init() {
        findMole()
        bubble.onClose = { [weak self] in self?.bubbleDidClose() }
    }

    func findMole() {
        mole = locator.locate()
    }

    // MARK: Previews

    /// Opens the last result, also when it failed, or starts a preview when there is nothing to show.
    func openPreview(_ task: MoleTask) {
        if previews[task] == nil || previews[task]?.phase == .cancelled { startPreview(task) }
        showsSession = false
        bubble.show(PreviewView(model: self, task: task), size: PreviewView.size) { [weak self] in
            self?.previews[task]?.phase != .running
        }
    }

    func startPreview(_ task: MoleTask) {
        guard previews[task]?.phase != .running, session?.phase != .running, let mole else { return }
        let process = PreviewProcess(executable: mole, task: task)
        previews[task] = PreviewRun(task: task)
        do {
            let events = try process.start()
            processes[task] = process
            Task {
                for await event in events { receive(event, for: task, from: process) }
            }
        } catch {
            previews[task]?.failToStart(error.localizedDescription)
        }
        updateIcon()
    }

    func cancelPreview(_ task: MoleTask) {
        processes.removeValue(forKey: task)?.cancel()
        previews[task]?.cancel()
        updateIcon()
    }

    func cancelPreviews() {
        for task in MoleTask.allCases { cancelPreview(task) }
    }

    private func receive(_ event: PreviewProcess.Event, for task: MoleTask, from process: PreviewProcess) {
        // A cancelled process can still print while it closes.
        guard processes[task] === process else { return }
        // The bubble grows with each part that Mole finds.
        withAnimation(Theme.reveal) {
            switch event {
            case .line(let line):
                previews[task]?.consume(line: line)
            case .exited(let code):
                processes[task] = nil
                previews[task]?.loadDetails()
                previews[task]?.end(exitCode: code)
                updateIcon()
            }
        }
    }

    // MARK: Live session

    /// Opens the window where the real command runs. Nothing starts until the user confirms there.
    /// A command that ended while its bubble was away still has a result to show, unless a newer preview asks to
    /// run it again.
    func openSession(_ task: MoleTask, replacingResult: Bool = false) {
        if session == nil || (session?.phase != .running && (replacingResult || session?.task != task)) {
            guard let mole else { return }
            let session = LiveSession(task: task, executable: mole)
            session.onPhaseChange = { [weak self] in self?.sessionPhaseDidChange() }
            self.session = session
        }
        guard let session else { return }
        showsSession = true
        bubble.show(LiveView(model: self, session: session), size: LiveView.size) { false }
    }

    func closeBubble() {
        bubble.close()
    }

    private func bubbleDidClose() {
        guard showsSession, session?.phase != .running else { return }
        session = nil
        updateIcon()
    }

    private func sessionPhaseDidChange() {
        guard let session else { return }
        switch session.phase {
        case .running:
            cancelPreviews()
        case .finished:
            // What the preview said is no longer true.
            previews[session.task] = nil
        case .ready, .failed: break
        }
        objectWillChange.send()
        updateIcon()
    }

    private func updateIcon() {
        if session?.phase == .running || previews.values.contains(where: { $0.phase == .running }) {
            icon.state = .running
        } else if session?.phase.hasFailed == true || previews.values.contains(where: \.hasFailed) {
            icon.state = .attention
        } else {
            icon.state = .idle
        }
    }
}

extension PreviewRun {
    var hasFailed: Bool {
        if case .failed = phase { return true }
        return false
    }
}

extension MoleTask {
    var title: LocalizedStringKey {
        switch self {
        case .clean: "Clean"
        case .optimize: "Optimize"
        }
    }

    var previewTitle: LocalizedStringKey {
        switch self {
        case .clean: "Cleanup preview"
        case .optimize: "Optimization preview"
        }
    }

    func icon(size: CGFloat) -> some View {
        Group {
            switch self {
            case .clean: Image(nsImage: Broom.image(size: size))
            case .optimize: Image(systemName: "gauge.medium").font(.system(size: size * 0.9, weight: .medium))
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}
