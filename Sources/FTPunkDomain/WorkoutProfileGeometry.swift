import Foundation
import CoreGraphics

/// Where one bar of the workout profile is drawn, in canvas points.
public struct ProfileBarFrame: Equatable, Sendable {
    /// The plan step the bar belongs to.
    public let step: Int
    /// The rectangle the bar's fill is clipped to. On the dashboard it is a slot narrower than the bar by the gap and
    /// has rounded corners; elsewhere it is the bar's own bounds with square corners.
    public let fill: CGRect
    public let fillCornerRadius: CGFloat
    /// True when the bar's top edge slopes (a ramp): its top then follows the bar's own line, not `fill`'s top.
    public let sloped: Bool
    /// `fill` inset by half a line width on every side, so a stroke centred on it stays inside the fill's slot
    /// and inside the canvas.
    public let outline: CGRect
    public let outlineCornerRadius: CGFloat
}

/// Pure layout of the profile chart's bars and of the outline around the current (or hovered) step, so the drawing
/// code stays thin and the outline can be tested against the fill.
public enum WorkoutProfileGeometry {
    public static let outlineLineWidth: CGFloat = 2

    public static func frames(bars: [ProfileBar], size: CGSize, left: CGFloat = 0, dashboard: Bool,
                              lineWidth: CGFloat = outlineLineWidth) -> [ProfileBarFrame] {
        guard size.width > 0, size.height > 0 else { return [] }
        let plotWidth = max(0, size.width - left)
        let gap = dashboard ? 4 * size.height / 52 : 0.5
        let radius = dashboard ? 8 * size.height / 52 : 0
        let inset = lineWidth / 2
        return bars.map { bar in
            let x0 = left + plotWidth * bar.start, x1 = left + plotWidth * bar.end
            let y0 = size.height * (1 - bar.startHeight), y1 = size.height * (1 - bar.endHeight)
            let top = min(y0, y1)
            let fill = CGRect(x: x0, y: top, width: max(1, x1 - x0 - gap), height: size.height - top)
            let outline = fill.insetBy(dx: min(inset, fill.width / 2), dy: min(inset, fill.height / 2))
            return ProfileBarFrame(step: bar.step, fill: fill, fillCornerRadius: radius, sloped: abs(y0 - y1) > 0.5,
                                   outline: outline, outlineCornerRadius: max(0, radius - inset))
        }
    }

    /// The outline shapes of one step: all of its bars as one shape, never a bar of another step. Bars of the step
    /// that touch each other (a ramp drawn as several bars) are joined into one rectangle spanning them.
    public static func outlines(forStep step: Int, in frames: [ProfileBarFrame]) -> [CGRect] {
        var result: [CGRect] = [], previousIndex: Int?
        for (index, frame) in frames.enumerated() where frame.step == step {
            if let last = result.last, let previousIndex, previousIndex == index - 1 { result[result.count - 1] = last.union(frame.outline) }
            else { result.append(frame.outline) }
            previousIndex = index
        }
        return result
    }
}
