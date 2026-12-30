import BackSweepCore
import SwiftUI

/// Bubble where the real command runs, in sight and with a terminal for the password.
struct LiveView: View {
    static let size = CGSize(width: 684, height: 520)

    @ObservedObject var model: AppModel
    @ObservedObject var session: LiveSession

    var body: some View {
        VStack(spacing: 14) {
            BubbleHeader(
                task: session.task, title: session.task.title, status: status,
                close: session.phase == .running ? nil : model.closeBubble)
            switch session.phase {
            case .ready: confirmation
            case .running, .finished: TerminalView(session: session)
            case .failed(let reason): failure(reason)
            }
            footer
        }
        .padding(16)
        .frame(height: Self.size.height)
    }

    private var status: Text {
        switch session.phase {
        case .ready: Text("Nothing has started yet")
        case .running where session.isStopping: Text("Stopping…")
        case .running: Text("Running. You can stop it at any time.")
        case .finished(.completed):
            Text(Image(systemName: "checkmark.circle.fill")).foregroundColor(Theme.success) + Text(verbatim: " ")
                + Text("Finished")
        case .finished(.stopped): Text("Stopped")
        case .finished(.failed(let code)): Text("Ended with code \(Int(code))")
        case .failed: Text("Could not start")
        }
    }

    private var confirmation: some View {
        VStack(spacing: 14) {
            Spacer()
            session.task.icon(size: 56)
                .overlay(alignment: .bottom) {
                    Capsule().fill(Theme.sweep).frame(width: 72, height: 4).offset(y: 10)
                }
                .padding(.bottom, 10)
            headline.font(.system(size: 22, weight: .semibold))
            (session.task == .clean
                ? Text(
                    "Mole will empty the Trash and delete caches, logs and leftovers of apps you removed. It does not ask again and it cannot be undone."
                )
                : Text(
                    "Mole will refresh system caches and services and repair common problems. It changes your system."))
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: 420)
            Text(
                "If it needs your password, you will type it in this window. backSweep passes it to macOS and never keeps it."
            )
            .multilineTextAlignment(.center)
            .foregroundStyle(Theme.secondaryText)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: 420)
            Spacer()
        }
        .font(.system(size: 13))
        .frame(maxWidth: .infinity)
        .card()
    }

    private var headline: Text {
        if session.task == .clean, let run = model.previews[.clean], run.phase == .finished, run.clean.totalBytes > 0 {
            return Text("Clean about \(run.clean.formattedTotal)?")
        }
        return session.task == .clean ? Text("Clean this Mac?") : Text("Optimize this Mac?")
    }

    private func failure(_ reason: String) -> some View {
        VStack(spacing: 8) {
            Spacer()
            Image(systemName: "exclamationmark.triangle.fill").font(.system(size: 34)).foregroundStyle(Theme.critical)
            Text("Mole could not start").font(.system(size: 15, weight: .semibold))
            Text(verbatim: reason).font(.system(size: 12)).foregroundStyle(Theme.secondaryText)
            Spacer()
        }
        .frame(maxWidth: .infinity)
        .card()
    }

    private var footer: some View {
        HStack(spacing: 8) {
            switch session.phase {
            case .ready:
                Button("See the preview first") { model.openPreview(session.task) }.buttonStyle(ActionButtonStyle())
                Spacer()
                Button("Cancel", action: model.closeBubble)
                    .buttonStyle(ActionButtonStyle())
                    .keyboardShortcut(.cancelAction)
                Button(session.task == .clean ? "Clean now" : "Optimize now", action: session.start)
                    .buttonStyle(ActionButtonStyle(kind: .primary))
            case .running:
                // Always in the same place, and never where another button was.
                Button("Stop", action: session.interrupt).buttonStyle(ActionButtonStyle())
                hint
                Spacer()
                if session.prompt == .systemCaches {
                    Button("Skip system caches") { session.send(" ") }.buttonStyle(ActionButtonStyle())
                    Button("Continue with password") { session.send("\r") }
                        .buttonStyle(ActionButtonStyle(kind: .primary))
                }
            case .finished, .failed:
                Spacer()
                Button("Exit", action: model.closeBubble)
                    .buttonStyle(ActionButtonStyle(kind: .primary))
                    .keyboardShortcut(.defaultAction)
            }
        }
        .frame(height: 32)
    }

    @ViewBuilder private var hint: some View {
        if session.prompt == .password {
            Label("What you type now is hidden. Press Return to send it.", systemImage: "lock.fill")
                .font(.system(size: 12))
                .foregroundStyle(Theme.secondaryText)
        }
    }
}
