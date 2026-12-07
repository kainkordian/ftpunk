import SwiftUI
import FTPunkDomain

/// A deliberate, secondary-styled action: press and hold for 1.5 s while a ring fills.
/// VoiceOver gets a custom action, and Mac can pass a keyboard shortcut.
struct HoldToConfirmButton: View {
    let title: String
    var holdingTitle = "Keep holding…"
    var systemImage: String?
    var accessibilityActionName: String
    var shortcut: KeyboardShortcut?
    var identifier = "hold-to-confirm"
    var dashboardScale: Double? = nil
    let action: () -> Void
    @State private var pressStart: Date?
    @Environment(\.colorSchemeContrast) private var contrast

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30, paused: pressStart == nil)) { clock in
            face(fraction: HoldProgress.fraction(held: pressStart.map { clock.date.timeIntervalSince($0) } ?? 0))
        }
        .modifier(HoverHighlight(pressed: pressStart != nil, radius: corner))
        .gesture(DragGesture(minimumDistance: 0)
            .onChanged { _ in if pressStart == nil { pressStart = Date() } }
            .onEnded { _ in pressStart = nil })
        .task(id: pressStart) {
            guard let start = pressStart else { return }
            while !Task.isCancelled {
                if HoldProgress.isComplete(held: Date().timeIntervalSince(start)) { pressStart = nil; action(); return }
                try? await Task.sleep(for: .milliseconds(40))
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title)
        .accessibilityHint("Press and hold for one and a half seconds, or use the \(accessibilityActionName) action.")
        .accessibilityAddTraits(.isButton)
        .accessibilityIdentifier(identifier)
        .accessibilityAction(named: accessibilityActionName, action)
        .background {
            if let shortcut { Button("", action: action).keyboardShortcut(shortcut).opacity(0).frame(width: 0, height: 0).accessibilityHidden(true) }
        }
    }

    // Split out of `body` with explicit types: as one expression it took the type checker over a second.
    private var scale: Double { dashboardScale ?? 1 }
    private var corner: CGFloat { dashboardScale.map { CGFloat(22 * $0) } ?? Radius.control }
    private var labelFont: Font { dashboardScale.map { Font.ftp(17 * $0, weight: .bold) } ?? .headline }
    private var labelColor: Color { dashboardScale == nil ? Color.primary : Color(red: 1, green: 156/255, blue: 203/255) }
    private var fillColor: Color { dashboardScale == nil ? Theme.surface : Color(red: 58/255, green: 28/255, blue: 46/255) }
    private var borderColor: Color { dashboardScale == nil ? Theme.secondary : Color.clear }
    private var minHeight: CGFloat { dashboardScale.map { CGFloat(44 * $0) } ?? 52 }

    @ViewBuilder private func ring(fraction: Double) -> some View {
        if dashboardScale == nil {
            ZStack {
                Circle().stroke(Theme.secondary.opacity(0.35), lineWidth: 3)
                Circle().trim(from: 0, to: fraction).stroke(Theme.accent, style: StrokeStyle(lineWidth: 3, lineCap: .round)).rotationEffect(.degrees(-90))
                if let systemImage { Image(systemName: systemImage).ftpText(.footnote) }
            }.frame(width: 26, height: 26)
        }
    }

    @ViewBuilder private func progressOutline(fraction: Double) -> some View {
        if dashboardScale != nil, fraction > 0 {
            Capsule().trim(from: 0, to: fraction).stroke(RideStyle.lime, lineWidth: 3)
        }
    }

    private func face(fraction: Double) -> some View {
        let label: Text = Text(pressStart == nil ? title : holdingTitle).font(labelFont)
        let row = HStack(spacing: Space.s) { ring(fraction: fraction); label }
            .hoverForeground(labelColor).multilineTextAlignment(.center)
            .padding(.horizontal, CGFloat(18 * scale)).padding(.vertical, dashboardScale == nil ? 12 : 6)
            .frame(maxWidth: .infinity, minHeight: minHeight)
        let lineWidth: CGFloat = contrast == .increased ? 2.5 : 1.5
        return row
            .hoverSurface(fillColor, in: RoundedRectangle(cornerRadius: corner))
            .overlay(RoundedRectangle(cornerRadius: Radius.control).strokeBorder(borderColor, lineWidth: lineWidth))
            .overlay { progressOutline(fraction: fraction) }
            .contentShape(RoundedRectangle(cornerRadius: Radius.control))
    }
}
