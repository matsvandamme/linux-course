import SwiftUI

extension View {
    /// The only way views apply custom Liquid Glass (DESIGN.md §2.10). Falls back to an opaque raised
    /// surface with a hairline when Reduce Transparency or Increase Contrast is on.
    public func adaptiveGlass<S: Shape>(in shape: S, interactive: Bool = false) -> some View {
        modifier(AdaptiveGlassModifier(shape: shape, interactive: interactive))
    }
}

private struct AdaptiveGlassModifier<S: Shape>: ViewModifier {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorSchemeContrast) private var contrast
    let shape: S
    let interactive: Bool

    func body(content: Content) -> some View {
        if reduceTransparency || contrast == .increased {
            content
                .background(Surface.raised, in: shape)
                .overlay(shape.stroke(Stroke.hairline, lineWidth: StrokeWidth.hairline))
        } else {
            content.glassEffect(interactive ? .regular.interactive() : .regular, in: shape)
        }
    }
}

/// Button style for floating controls: glass normally, bordered and opaque under the accessibility fallbacks.
public struct AdaptiveGlassButtonStyle: PrimitiveButtonStyle {
    public init() {}

    public func makeBody(configuration: Configuration) -> some View {
        AdaptiveGlassButton(configuration: configuration)
    }
}

private struct AdaptiveGlassButton: View {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorSchemeContrast) private var contrast
    let configuration: PrimitiveButtonStyleConfiguration

    var body: some View {
        if reduceTransparency || contrast == .increased {
            Button(role: configuration.role, action: configuration.trigger) { configuration.label }
                .buttonStyle(.bordered)
        } else {
            Button(role: configuration.role, action: configuration.trigger) { configuration.label }
                .buttonStyle(.glass)
        }
    }
}

extension PrimitiveButtonStyle where Self == AdaptiveGlassButtonStyle {
    public static var adaptiveGlass: AdaptiveGlassButtonStyle { AdaptiveGlassButtonStyle() }
}
