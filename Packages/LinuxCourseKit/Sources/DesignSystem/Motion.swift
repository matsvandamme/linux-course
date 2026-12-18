import SwiftUI

/// Animation tokens (DESIGN.md §2.9). Every curve is a spring under 0.35 s; Reduce Motion swaps in a fade.
public enum Motion: Sendable {
    case quick
    case standard
    case emphasized

    public var duration: Double {
        switch self {
        case .quick: 0.18
        case .standard: 0.25
        case .emphasized: 0.32
        }
    }

    var bounce: Double {
        switch self {
        case .quick: 0
        case .standard: 0.1
        case .emphasized: 0.25
        }
    }

    var reducedDuration: Double { self == .quick ? 0.15 : 0.2 }

    public func animation(reduceMotion: Bool) -> Animation {
        reduceMotion ? .easeInOut(duration: reducedDuration) : .spring(duration: duration, bounce: bounce)
    }

    /// Insertion/removal transition: a gentle move+fade, or a pure fade under Reduce Motion.
    public static func transition(reduceMotion: Bool, edge: Edge = .top) -> AnyTransition {
        reduceMotion ? .opacity : .opacity.combined(with: .move(edge: edge))
    }
}

extension View {
    /// `.animation(_:value:)` using a motion token that respects Reduce Motion.
    public func motion<V: Equatable>(_ token: Motion, value: V) -> some View {
        modifier(MotionModifier(token: token, value: value))
    }
}

private struct MotionModifier<V: Equatable>: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let token: Motion
    let value: V

    func body(content: Content) -> some View {
        content.animation(token.animation(reduceMotion: reduceMotion), value: value)
    }
}

/// Runs `body` inside a token animation, honouring Reduce Motion.
@MainActor
public func withMotion<Result>(_ token: Motion, reduceMotion: Bool, _ body: () throws -> Result) rethrows -> Result {
    try withAnimation(token.animation(reduceMotion: reduceMotion), body)
}
