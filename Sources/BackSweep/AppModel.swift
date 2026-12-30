import BackSweepCore
import SwiftUI

@MainActor
final class AppModel: ObservableObject {
    @Published private(set) var mole: URL?
    @Published private(set) var previews: [MoleTask: PreviewRun] = [:]
    /// One for each command, so preparing one does not lose the result of the other.
    @Published private(set) var sessions: [MoleTask: LiveSession] = [:]

    let icon = StatusIcon()

    private let locator = MoleLocator()
    private let bubble = BubbleController()
    private var processes: [MoleTask: PreviewProcess] = [:]
    private var shownSession: LiveSession?

    init() {
        findMole()
        bubble.onClose = { [weak self] in self?.bubbleDidClose() }
    }

    var runningSession: LiveSession? { sessions.values.first { $0.phase == .running } }

    func findMole() {
        mole = locator.locate()
    }

    // MARK: Previews

    /// Opens the last result, also when it failed, or starts a preview when there is nothing to show.
    func openPreview(_ task: MoleTask) {
        if previews[task] == nil || previews[task]?.phase == .cancelled { startPreview(task) }
        shownSession = nil
        bubble.show(PreviewView(model: self, task: task), size: PreviewView.size) { [weak self] in
            self?.previews[task]?.phase != .running
        }
    }

    func startPreview(_ task: MoleTask) {
        guard previews[task]?.phase != .running, runningSession == nil else { return }
        // It can be gone since the menu last looked for it.
        findMole()
        previews[task] = PreviewRun(task: task)
        defer { updateIcon() }
        guard let mole else {
            previews[task]?.failToStart(NSLocalizedString("Mole is not installed", comment: ""))
            return
        }
        let process = PreviewProcess(executable: mole, task: task)
        do {
            let events = try process.start()
            processes[task] = process
            Task {
                for await event in events { receive(event, for: task, from: process) }
            }
        } catch {
            previews[task]?.failToStart(error.localizedDescription)
        }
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
        // One that never started has nothing to show, and Mole can have moved since then.
        if runningSession == nil, replacingResult || (sessions[task]?.phase ?? .ready) == .ready {
            findMole()
            let session = LiveSession(task: task, executable: mole)
            session.onPhaseChange = { [weak self, weak session] in
                guard let session else { return }
                self?.phaseDidChange(of: session)
            }
            sessions[task] = session
        }
        guard let session = runningSession ?? sessions[task] else { return }
        shownSession = session
        bubble.show(LiveView(model: self, session: session), size: LiveView.size) { false }
    }

    func closeBubble() {
        bubble.close()
    }

    private func bubbleDidClose() {
        guard let session = shownSession else { return }
        shownSession = nil
        guard session.phase != .running else { return }
        sessions[session.task] = nil
        updateIcon()
    }

    private func phaseDidChange(of session: LiveSession) {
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
        if runningSession != nil || previews.values.contains(where: { $0.phase == .running }) {
            icon.state = .running
        } else if sessions.values.contains(where: { $0.phase.hasFailed })
            || previews.values.contains(where: \.hasFailed)
        {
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
