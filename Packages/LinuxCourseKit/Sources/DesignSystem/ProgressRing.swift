import SwiftUI

/// A level-tinted progress ring (DESIGN.md §3.4). Decorative to VoiceOver: callers supply the value
/// on the enclosing element.
public struct ProgressRing: View {
    public enum Size: Sendable {
        case sidebar, row, level, overall

        var diameter: CGFloat {
            switch self {
            case .sidebar: 16
            case .row: 20
            case .level: 72
            case .overall: 140
            }
        }

        var lineWidth: CGFloat {
            switch self {
            case .sidebar: 2.5
            case .row: 3
            case .level: 8
            case .overall: 12
            }
        }
    }

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let value: Double
    let tint: Color
    let size: Size

    public init(value: Double, tint: Color, size: Size) {
        self.value = min(max(value, 0), 1)
        self.tint = tint
        self.size = size
    }

    public var body: some View {
        ZStack {
            Circle()
                .stroke(.quaternary, lineWidth: size.lineWidth)
            Circle()
                .trim(from: 0, to: value)
                .stroke(tint, style: StrokeStyle(lineWidth: size.lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .id(reduceMotion ? value : 0)
                .transition(.opacity)
        }
        .frame(width: size.diameter, height: size.diameter)
        .motion(.standard, value: value)
        .accessibilityHidden(true)
    }
}
