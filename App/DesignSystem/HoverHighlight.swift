import SwiftUI

private struct HoverActiveKey: EnvironmentKey { static let defaultValue = false }
extension EnvironmentValues {
    var ftpHoverActive: Bool {
        get { self[HoverActiveKey.self] }
        set { self[HoverActiveKey.self] = newValue }
    }
}

/// Native button semantics remain intact. Touch keeps the existing appearance.
struct HoverHighlight: ViewModifier {
    var pressed = false
    var radius = Radius.control
    var card = true
    @Environment(\.isEnabled) private var enabled
    @Environment(\.colorSchemeContrast) private var contrast
    @State private var hovering = false
    func body(content: Content) -> some View {
        #if os(macOS)
        let active = enabled && (hovering || pressed)
        content.environment(\.ftpHoverActive, active)
            .background(active ? Theme.raised : .clear, in: RoundedRectangle(cornerRadius: radius))
            .overlay(RoundedRectangle(cornerRadius: radius)
                .strokeBorder(Theme.accent.opacity(active && card ? (contrast == .increased ? 1 : 0.6) : 0), lineWidth: 1.5)
                .allowsHitTesting(false))
            .opacity(active && pressed ? 0.85 : 1)
            .onHover { hovering = $0 }
            .animation(.easeInOut(duration: 0.12), value: active)
        #else
        content
        #endif
    }
}
struct HoverButtonStyle: ButtonStyle {
    var radius = Radius.control
    var card = true
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.modifier(HoverHighlight(pressed: configuration.isPressed, radius: radius, card: card))
    }
}
private struct HoverSurface<S: Shape>: ViewModifier {
    let fill: Color
    let shape: S
    @Environment(\.ftpHoverActive) private var active
    func body(content: Content) -> some View { content.background(active ? Theme.raised : fill, in: shape) }
}
private struct HoverForeground: ViewModifier {
    let color: Color
    @Environment(\.ftpHoverActive) private var active
    func body(content: Content) -> some View { content.foregroundStyle(active ? Theme.text : color) }
}
extension View {
    func hoverSurface<S: Shape>(_ fill: Color, in shape: S) -> some View { modifier(HoverSurface(fill: fill, shape: shape)) }
    func hoverForeground(_ color: Color) -> some View { modifier(HoverForeground(color: color)) }
}
