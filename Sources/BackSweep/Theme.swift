import SwiftUI

enum Theme {
    static let background = color(light: 0xFFFFFF, dark: 0x0F1011)
    static let card = color(light: 0xF6F6F7, dark: 0x18191B)
    static let hover = color(light: 0xEDEDEF, dark: 0x202225)
    static let hairline = color(light: 0xE2E2E5, dark: 0x2A2D31)
    static let secondaryText = color(light: 0x5F6166, dark: 0xA3A5AA)
    static let accent = color(light: 0x257DE0, dark: 0x338CED)
    static let track = color(light: 0xE7E7E9, dark: 0x2B2D31)
    static let rest = color(light: 0xB4B6BB, dark: 0x5C5F66)
    static let warning = color(light: 0xC77700, dark: 0xFBB315)
    static let critical = color(light: 0xC93031, dark: 0xF26A6B)
    static let success = color(light: 0x00805E, dark: 0x3CCB9A)

    /// Order checked for color blindness: neighbors in the chart can always be told apart.
    private static let series = [
        color(light: 0x257DE0, dark: 0x338CED), color(light: 0xF47230, dark: 0xE76624),
        color(light: 0x00B894, dark: 0x00A888), color(light: 0xF2A600, dark: 0xD28E05),
        color(light: 0xEE7FAC, dark: 0xE24D8B), color(light: 0x008A17, dark: 0x0AAC23),
    ]

    static func series(_ index: Int) -> Color {
        series.indices.contains(index) ? series[index] : rest
    }

    static let reveal = Animation.timingCurve(0.22, 1, 0.36, 1, duration: 0.28)

    private static func color(light: UInt32, dark: UInt32) -> Color {
        Color(
            nsColor: NSColor(name: nil) { appearance in
                let isDark = appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
                return NSColor(hex: isDark ? dark : light)
            })
    }
}

extension NSColor {
    convenience init(hex: UInt32) {
        self.init(
            srgbRed: CGFloat(hex >> 16 & 0xFF) / 255, green: CGFloat(hex >> 8 & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
    }
}

extension Int64 {
    var formattedSize: String { formatted(.byteCount(style: .file)) }
}

struct ActionButtonStyle: ButtonStyle {
    enum Kind {
        case primary, secondary
    }

    var kind = Kind.secondary

    func makeBody(configuration: Configuration) -> some View {
        ActionButton(kind: kind, configuration: configuration)
    }

    private struct ActionButton: View {
        let kind: Kind
        let configuration: Configuration

        @Environment(\.isEnabled) private var isEnabled
        @State private var isHovered = false

        var body: some View {
            configuration.label
                .font(.system(size: 13, weight: .medium))
                .lineLimit(1)
                .fixedSize()
                .padding(.horizontal, 14)
                .frame(height: 32)
                .foregroundStyle(kind == .primary ? Theme.background : Color.primary)
                .background(background, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                .overlay {
                    if kind == .secondary {
                        RoundedRectangle(cornerRadius: 8, style: .continuous).stroke(Theme.hairline)
                    }
                }
                .contentShape(Rectangle())
                .opacity(isEnabled ? 1 : 0.4)
                .scaleEffect(configuration.isPressed ? 0.98 : 1)
                .onHover { isHovered = $0 }
                .animation(.easeOut(duration: 0.15), value: isHovered)
        }

        private var background: Color {
            switch kind {
            case .primary: Color.primary.opacity(isHovered ? 0.85 : 1)
            case .secondary: isHovered ? Theme.hover : Theme.card
            }
        }
    }
}

struct IconButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 11, weight: .semibold))
            .foregroundStyle(Theme.secondaryText)
            .frame(width: 24, height: 24)
            .background(configuration.isPressed ? Theme.hover : Theme.card, in: Circle())
            .contentShape(Circle())
    }
}

extension View {
    func card(padding: CGFloat = 14) -> some View {
        self.padding(padding)
            .background(Theme.card, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(Theme.hairline))
    }
}

/// Title row shared by the bubbles.
struct BubbleHeader: View {
    let task: MoleTaskHeader
    let status: Text
    var close: (() -> Void)?

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: task.symbol)
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(Theme.accent)
                .frame(width: 32, height: 32)
                .background(Theme.accent.opacity(0.12), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 1) {
                Text(task.title).font(.system(size: 14, weight: .semibold))
                status.font(.system(size: 12)).foregroundStyle(Theme.secondaryText).lineLimit(1)
            }
            Spacer(minLength: 8)
            if let close {
                Button(action: close) { Image(systemName: "xmark") }
                    .buttonStyle(IconButtonStyle())
                    .accessibilityLabel(Text("Close"))
            }
        }
    }
}

struct MoleTaskHeader {
    let title: LocalizedStringKey
    let symbol: String
}

/// Turning arc for work with no known end.
struct SweepIndicator: View {
    var lineWidth: CGFloat = 2
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isTurning = false

    var body: some View {
        Circle()
            .trim(from: 0, to: 0.7)
            .stroke(
                AngularGradient(
                    colors: [Theme.accent.opacity(0), Theme.accent], center: .center, startAngle: .degrees(0),
                    endAngle: .degrees(252)),
                style: StrokeStyle(lineWidth: lineWidth, lineCap: .round)
            )
            .padding(lineWidth / 2)
            .rotationEffect(.degrees(isTurning ? 360 : 0))
            .onAppear {
                guard !reduceMotion else { return }
                withAnimation(.linear(duration: 1.1).repeatForever(autoreverses: false)) { isTurning = true }
            }
            .accessibilityHidden(true)
    }
}
