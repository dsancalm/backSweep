import SwiftUI

/// Menu bar icon. The broom swings while something is running.
@MainActor
final class StatusIcon: ObservableObject {
    enum State {
        case idle, running, attention
    }

    @Published private(set) var image = Broom.image()

    var state = State.idle {
        didSet { if state != oldValue { apply() } }
    }

    private var timer: Timer?
    private var step = 0

    private func apply() {
        timer?.invalidate()
        timer = nil
        step = 0
        image = Broom.image(hasBadge: state == .attention)
        guard state == .running, !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion else { return }
        let timer = Timer(timeInterval: 0.1, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.advance() }
        }
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    private func advance() {
        step += 1
        image = Broom.image(angle: sin(Double(step) * 0.6) * 14)
    }
}

struct StatusLabel: View {
    @ObservedObject var icon: StatusIcon

    var body: some View {
        Image(nsImage: icon.image)
            .accessibilityLabel(label)
    }

    private var label: Text {
        switch icon.state {
        case .idle: Text(verbatim: "backSweep")
        case .running: Text("backSweep, running")
        case .attention: Text("backSweep, the last preview failed")
        }
    }
}

enum Broom {
    /// Template image, so macOS paints it to match the menu bar. It is drawn on a grid of 18 points.
    static func image(size: CGFloat = 18, angle: Double = 0, hasBadge: Bool = false) -> NSImage {
        let image = NSImage(size: NSSize(width: size, height: size), flipped: false) { _ in
            let scale = NSAffineTransform()
            scale.scale(by: size / 18)
            scale.concat()
            let swing = NSAffineTransform()
            swing.translateX(by: 14.5, yBy: 16)
            swing.rotate(byDegrees: angle)
            swing.translateX(by: -14.5, yBy: -16)
            NSGraphicsContext.saveGraphicsState()
            swing.concat()
            NSColor.black.set()
            handle.stroke()
            head.fill()
            NSGraphicsContext.current?.compositingOperation = .clear
            bristles.stroke()
            NSGraphicsContext.restoreGraphicsState()
            if hasBadge {
                NSGraphicsContext.current?.compositingOperation = .clear
                NSBezierPath(ovalIn: NSRect(x: 10, y: -0.5, width: 8.5, height: 8.5)).fill()
                NSGraphicsContext.current?.compositingOperation = .sourceOver
                NSBezierPath(ovalIn: NSRect(x: 11.5, y: 1, width: 5.5, height: 5.5)).fill()
            }
            return true
        }
        image.isTemplate = true
        return image
    }

    private static let handle = line(from: NSPoint(x: 15.5, y: 16.2), to: NSPoint(x: 10.6, y: 10.2), width: 1.7)

    private static let head: NSBezierPath = {
        let path = NSBezierPath()
        path.move(to: NSPoint(x: 11.9, y: 8.7))
        path.line(to: NSPoint(x: 8.9, y: 11.2))
        path.curve(
            to: NSPoint(x: 1.2, y: 7.6), controlPoint1: NSPoint(x: 6.6, y: 10.6), controlPoint2: NSPoint(x: 3.6, y: 9.8)
        )
        path.curve(
            to: NSPoint(x: 8.8, y: 1.2), controlPoint1: NSPoint(x: 2.6, y: 4.2), controlPoint2: NSPoint(x: 5.6, y: 1.6))
        path.curve(
            to: NSPoint(x: 11.9, y: 8.7), controlPoint1: NSPoint(x: 10.8, y: 3.4), controlPoint2: NSPoint(x: 12, y: 6))
        path.close()
        return path
    }()

    private static let bristles: NSBezierPath = {
        let path = line(from: NSPoint(x: 9.2, y: 9), to: NSPoint(x: 3.4, y: 5), width: 1)
        path.append(line(from: NSPoint(x: 10.2, y: 8.2), to: NSPoint(x: 6.2, y: 2.4), width: 1))
        path.lineWidth = 1
        return path
    }()

    private static func line(from start: NSPoint, to end: NSPoint, width: CGFloat) -> NSBezierPath {
        let path = NSBezierPath()
        path.move(to: start)
        path.line(to: end)
        path.lineWidth = width
        path.lineCapStyle = .round
        return path
    }
}
