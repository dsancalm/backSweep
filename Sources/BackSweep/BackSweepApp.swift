import SwiftUI

@main
struct BackSweepApp: App {
    @NSApplicationDelegateAdaptor private var delegate: AppDelegate

    var body: some Scene {
        MenuBarExtra {
            HomeView(model: delegate.model)
        } label: {
            StatusLabel(icon: delegate.model.icon)
        }
        .menuBarExtraStyle(.window)
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    let model = AppModel()

    /// Quitting closes the terminal, and that would cut a cleanup in half.
    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        guard model.session?.phase == .running else { return .terminateNow }
        let alert = NSAlert()
        alert.messageText = String(localized: "Mole is still running")
        alert.informativeText = String(localized: "If you quit now, the current operation stops halfway.")
        alert.addButton(withTitle: String(localized: "Keep running"))
        alert.addButton(withTitle: String(localized: "Quit anyway")).hasDestructiveAction = true
        NSApp.activate(ignoringOtherApps: true)
        return alert.runModal() == .alertFirstButtonReturn ? .terminateCancel : .terminateNow
    }

    func applicationWillTerminate(_ notification: Notification) {
        model.cancelPreviews()
    }
}
