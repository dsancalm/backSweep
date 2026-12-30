import SwiftUI

/// Shows a bubble that comes out of the menu bar icon. `MenuBarExtra` closes its own window as soon as it loses
/// the focus, and a cleanup that waits for a password has to stay on screen.
@MainActor
final class BubbleController: NSObject {
    /// Space around the bubble for the shadow.
    static let margin: CGFloat = 28

    var onClose: () -> Void = {}

    private var panel: BubblePanel?
    private var closesOnClickOutside: () -> Bool = { false }

    override init() {
        super.init()
        // A click and not the loss of focus, because the questions of macOS about permissions take the focus too.
        NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] event in
            let isRepeated = event.clickCount > 1
            trace("outside \(event.clickCount) \(event.timestamp)")
            MainActor.assumeIsolated {
                // The second click of a double click on the menu would close the bubble that the first one opened.
                guard let self, !isRepeated, self.closesOnClickOutside() else { return }
                self.close()
            }
        }
        NotificationCenter.default.addObserver(
            self, selector: #selector(windowDidBecomeKey), name: NSWindow.didBecomeKeyNotification, object: nil)
    }

    /// `size` is the largest the bubble can be. Below that its height follows the content.
    func show(_ content: some View, size: CGSize, closesOnClickOutside: @escaping () -> Bool) {
        Self.closeMenu()
        let previous = panel

        let anchor = Self.anchor()
        let width = size.width + Self.margin * 2
        let height = size.height + BubbleShape.arrowHeight + Self.margin * 2
        let visible = anchor.screen.visibleFrame
        let x = min(max(anchor.x - width / 2, visible.minX - Self.margin + 8), visible.maxX - width + Self.margin - 8)
        let frame = NSRect(x: x, y: anchor.y - height + Self.margin, width: width, height: height)

        let panel = BubblePanel(contentRect: frame)
        panel.contentView = BubbleHostingView(
            rootView: VStack(spacing: 0) {
                BubbleChrome(width: size.width, arrowX: anchor.x - x - Self.margin, isShown: previous != nil) {
                    content.frame(width: size.width)
                }
                Spacer(minLength: 0)
            }
            .frame(width: width, height: height))
        panel.onEscape = { [weak self] in self?.close() }
        self.panel = panel
        self.closesOnClickOutside = closesOnClickOutside
        panel.setFrame(frame, display: true)
        panel.makeKeyAndOrderFront(nil)
        previous?.orderOut(nil)
    }

    func close() {
        guard let panel else { return }
        self.panel = nil
        panel.orderOut(nil)
        onClose()
    }

    /// The menu and the bubble take the same place, so opening the menu puts the bubble away.
    /// A running command goes on, and the menu offers to show it again.
    @objc private func windowDidBecomeKey(_ notification: Notification) {
        guard let window = notification.object as? NSWindow, Self.isMenu(window) else { return }
        close()
    }

    /// `MenuBarExtra` has no call to close its menu, so this presses the icon as the user would.
    private static func closeMenu() {
        guard NSApp.windows.contains(where: { isMenu($0) && $0.isVisible }) else { return }
        for window in NSApp.windows where window.className.contains("NSStatusBarWindow") {
            button(in: window.contentView)?.performClick(nil)
        }
    }

    private static func button(in view: NSView?) -> NSStatusBarButton? {
        if let button = view as? NSStatusBarButton { return button }
        return view?.subviews.lazy.compactMap { button(in: $0) }.first
    }

    private static func isMenu(_ window: NSWindow) -> Bool {
        window.className.contains("MenuBarExtra")
    }

    /// Point at the bottom of the icon. With several displays AppKit reports the icon of one of them, so on the
    /// others the menu, which opens aligned with the icon, gives the position.
    private static func anchor() -> (x: CGFloat, y: CGFloat, screen: NSScreen) {
        let mouse = NSEvent.mouseLocation
        let screen = NSScreen.screens.first { $0.frame.contains(mouse) } ?? NSScreen.main ?? NSScreen.screens[0]
        let icons = NSApp.windows.filter { $0.className.contains("NSStatusBarWindow") }.map(\.frame)
        if let icon = icons.first(where: { screen.frame.intersects($0) && $0.width > 0 }) {
            return (icon.midX, min(icon.minY, screen.visibleFrame.maxY), screen)
        }
        if let menu = NSApp.windows.first(where: { isMenu($0) && screen.frame.intersects($0.frame) }) {
            return (menu.frame.minX + 18, screen.visibleFrame.maxY, screen)
        }
        return (mouse.x, screen.visibleFrame.maxY, screen)
    }
}

private final class BubblePanel: NSPanel {
    var onEscape: () -> Void = {}
    private let shownAt = ProcessInfo.processInfo.systemUptime
    /// Also true until the first click: the end of the one that opened the bubble can arrive here.
    private var ignoresClick = true

    init(contentRect: NSRect) {
        super.init(
            contentRect: contentRect, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        level = .popUpMenu
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        isReleasedWhenClosed = false
        hidesOnDeactivate = false
        animationBehavior = .none
        title = "backSweep"
    }

    override var canBecomeKey: Bool { true }

    /// Leaves out the second click of a double click. The first one can change the buttons, and the second would press
    /// what is now under the pointer, such as the confirmation of a cleanup.
    override func sendEvent(_ event: NSEvent) {
        if event.type == .leftMouseDown {
            let shownFor = ProcessInfo.processInfo.systemUptime - shownAt
            ignoresClick = event.clickCount > 1 || shownFor < NSEvent.doubleClickInterval
            trace("inside \(isKeyWindow) \(event.clickCount) \(event.timestamp) \(shownFor)")
        }
        let isClick = [.leftMouseDown, .leftMouseDragged, .leftMouseUp].contains(event.type)
        if !(isClick && ignoresClick) { super.sendEvent(event) }
    }

    override func cancelOperation(_ sender: Any?) {
        onEscape()
    }
}

/// One click is enough, also when another window has taken the keyboard in the meantime.
private final class BubbleHostingView<Content: View>: NSHostingView<Content> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

private struct BubbleChrome<Content: View>: View {
    let width: CGFloat
    let arrowX: CGFloat
    /// From the start when it takes the place of another bubble. While it is transparent, clicks go through it.
    @State var isShown: Bool
    @ViewBuilder let content: Content

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let shape = BubbleShape(arrowX: arrowX)
        content
            .padding(.top, BubbleShape.arrowHeight)
            .background(Theme.background, in: shape)
            .clipShape(shape)
            .overlay(shape.stroke(Theme.hairline, lineWidth: 1))
            .shadow(color: .black.opacity(0.28), radius: 16, y: 8)
            .scaleEffect(isShown || reduceMotion ? 1 : 0.95, anchor: anchor)
            .opacity(isShown ? 1 : 0)
            .padding(BubbleController.margin)
            .onAppear {
                withAnimation(reduceMotion ? .linear(duration: 0.12) : Theme.reveal) { isShown = true }
            }
    }

    private var anchor: UnitPoint { UnitPoint(x: arrowX / width, y: 0) }
}

/// Rounded rectangle with an arrow on the top edge.
struct BubbleShape: Shape {
    static let arrowHeight: CGFloat = 10
    private static let arrowHalfWidth: CGFloat = 13
    private static let radius: CGFloat = 18

    var arrowX: CGFloat

    func path(in rect: CGRect) -> Path {
        let body = CGRect(
            x: rect.minX, y: rect.minY + Self.arrowHeight, width: rect.width, height: rect.height - Self.arrowHeight)
        let limit = Self.radius + Self.arrowHalfWidth
        let tip = min(max(rect.minX + arrowX, body.minX + limit), body.maxX - limit)
        var path = Path()
        path.move(to: CGPoint(x: tip - Self.arrowHalfWidth, y: body.minY))
        path.addCurve(
            to: CGPoint(x: tip, y: rect.minY), control1: CGPoint(x: tip - 6, y: body.minY),
            control2: CGPoint(x: tip - 4, y: rect.minY))
        path.addCurve(
            to: CGPoint(x: tip + Self.arrowHalfWidth, y: body.minY), control1: CGPoint(x: tip + 4, y: rect.minY),
            control2: CGPoint(x: tip + 6, y: body.minY))
        let corners = [
            CGPoint(x: body.maxX, y: body.minY), CGPoint(x: body.maxX, y: body.maxY),
            CGPoint(x: body.minX, y: body.maxY), CGPoint(x: body.minX, y: body.minY),
        ]
        for (index, corner) in corners.enumerated() {
            let next =
                index + 1 < corners.count ? corners[index + 1] : CGPoint(x: tip - Self.arrowHalfWidth, y: body.minY)
            path.addArc(tangent1End: corner, tangent2End: next, radius: Self.radius)
        }
        path.closeSubpath()
        return path
    }
}

/// TEMP
func trace(_ line: String) {
    let file = "/tmp/clicks.txt"
    let old = (try? String(contentsOfFile: file, encoding: .utf8)) ?? ""
    try? (old + line + "\n").write(toFile: file, atomically: true, encoding: .utf8)
}
