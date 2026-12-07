import SwiftUI
import FTPunkDomain

/// Step profile of a workout: bar height is the target on a fixed 0–130 % of FTP scale (so a VO2max set looks
/// taller than tempo on every card), ramps are slanted, and an optional marker shows progress. Bars are coloured by
/// intensity zone. Without an FTP there are no percentages, so heights follow the plan's own peak and the bars are
/// neutral. Drawn with a Canvas, so it stays cheap on the ride screen.
struct WorkoutProfileChart: View {
    let plan: TrainingPlan
    var intensity = 100
    var currentStep: Int?
    var progressSeconds: Double?
    var height: CGFloat = 70
    /// Set to make the chart inspectable: hover (Mac), touch-drag (iOS) and VoiceOver steps. Nil keeps it a plain picture.
    var selectedStep: Binding<Int?>?
    /// Labels "50 %" and "100 %" on the left edge (only with an FTP).
    var showsAxis = false
    /// False when the rider has no FTP yet: tooltips then show durations only.
    var showsValues = true
    /// Heart rate recorded so far, on the training clock (`WorkoutClock.heartRate`), drawn as a red line over the bars.
    /// Its own scale: 0 to 200 bpm (or the highest reading, if higher), so it reads beside the targets, not against them.
    var heartRate: [(time: Double, bpm: Int)] = []

    var stepHeartRates: [Double?] = []
    var dashboard = false

    private var axisWidth: CGFloat {
        let hasFTP: Bool = plan.ftpWatts.map { $0 > 0 } ?? false
        return showsAxis && showsValues && hasFTP ? 36 : 0
    }

    var body: some View {
        let bars: [ProfileBar] = WorkoutProfile.bars(for: plan, intensity: intensity)
        let segments: [ProfileSegment] = WorkoutProfile.segments(for: plan, intensity: intensity)
        let total: Double = max(1, plan.duration)
        let hasFTP: Bool = plan.ftpWatts.map { $0 > 0 } ?? false
        let left: CGFloat = axisWidth
        let shape = RoundedRectangle(cornerRadius: 8)
        let chartHeight: CGFloat = height + (stepHeartRates.isEmpty ? 0 : 22)
        let backdrop: Color = dashboard ? Color.clear : Theme.secondary.opacity(0.08)
        return profileCanvas(bars: bars, segments: segments, total: total, hasFTP: hasFTP, left: left)
            .safeAreaInset(edge: .bottom, spacing: 2) { stepHeartRateRow(segments: segments, total: total) }
            .frame(height: chartHeight).clipShape(shape)
            .background(backdrop, in: shape)
            .overlay { interactionLayer(left: left, bars: bars) }
            .modifier(accessibility(hasFTP: hasFTP))
    }

    // `body` is built from small typed pieces: as one expression the CI compiler (Xcode 16) gave up type-checking it.
    private func profileCanvas(bars: [ProfileBar], segments: [ProfileSegment], total: Double, hasFTP: Bool, left: CGFloat) -> some View {
        let selected: Int? = selectedStep?.wrappedValue
        return Canvas { (context: inout GraphicsContext, size: CGSize) in
            draw(in: &context, size: size, bars: bars, segments: segments, total: total, hasFTP: hasFTP, left: left, selected: selected)
        }
    }

    @ViewBuilder private func stepHeartRateRow(segments: [ProfileSegment], total: Double) -> some View {
        if !stepHeartRates.isEmpty {
            GeometryReader { (geo: GeometryProxy) in
                let width: CGFloat = geo.size.width
                ForEach(Array(segments.enumerated()), id: \.offset) { (index: Int, segment: ProfileSegment) in
                    stepHeartRateLabel(index: index, segment: segment, total: total, width: width)
                }
            }.frame(height: 20)
        }
    }

    @ViewBuilder private func stepHeartRateLabel(index: Int, segment: ProfileSegment, total: Double, width: CGFloat) -> some View {
        if index < stepHeartRates.count, let average = stepHeartRates[index] {
            let labelWidth: CGFloat = width * CGFloat((segment.end - segment.start) / total)
            let centre: CGFloat = width * CGFloat((segment.start + segment.end) / 2 / total)
            Text("♥ \(Int(average.rounded()))").font(.ftp(19, weight: .bold)).foregroundStyle(Theme.heart)
                .frame(width: labelWidth)
                .position(x: centre, y: 10)
        }
    }

    private func accessibility(hasFTP: Bool) -> ChartAccessibility {
        let peak: Double = WorkoutProfile.peakWatts(for: plan, intensity: intensity)
        let steps: [WorkoutStepSummary] = selectedStep == nil ? [] : WorkoutPreview.steps(for: plan, intensity: intensity, showValues: showsValues)
        return ChartAccessibility(interactive: selectedStep != nil, label: accessibilityValue(peak: peak, hasFTP: hasFTP), steps: steps)
    }

    // The Canvas drawing lives in typed helpers: one long closure made the Swift type checker time out on CI.
    private func draw(in context: inout GraphicsContext, size: CGSize, bars: [ProfileBar], segments: [ProfileSegment],
                      total: Double, hasFTP: Bool, left: CGFloat, selected: Int?) {
        let plotWidth: CGFloat = size.width - left
        drawAxis(in: &context, size: size, left: left, hasFTP: hasFTP)
        drawBars(in: &context, size: size, bars: bars, segments: segments, left: left, plotWidth: plotWidth, selected: selected)
        drawHeartRate(in: &context, size: size, total: total, left: left, plotWidth: plotWidth)
        if let progressSeconds {
            let x: CGFloat = left + plotWidth * CGFloat(min(1, max(0, progressSeconds / total)))
            context.fill(Path(CGRect(x: x - 1.5, y: 0, width: 3, height: size.height)), with: .color(.primary))
        }
    }

    private func drawAxis(in context: inout GraphicsContext, size: CGSize, left: CGFloat, hasFTP: Bool) {
        if left > 0 {
            for percent in [50.0, 100.0] {
                let y: CGFloat = size.height * CGFloat(1 - percent / WorkoutProfile.scaleMaxPercent)
                let label: Text = Text("\(Int(percent)) %").font(.ftp(.caption2)).monospacedDigit().foregroundStyle(Theme.secondary)
                context.draw(label, at: CGPoint(x: left - 4, y: y), anchor: .trailing)
            }
        }
        guard hasFTP && !dashboard else { return }
        // 100 % of FTP, so each bar can be read against the rider's threshold.
        let y: CGFloat = size.height * CGFloat(1 - 100 / WorkoutProfile.scaleMaxPercent)
        var line = Path(); line.move(to: CGPoint(x: left, y: y)); line.addLine(to: CGPoint(x: size.width, y: y))
        context.stroke(line, with: .color(Theme.secondary.opacity(0.45)), style: StrokeStyle(lineWidth: 1, dash: [3, 3]))
    }

    private func barPath(_ bar: ProfileBar, size: CGSize, left: CGFloat, plotWidth: CGFloat) -> Path {
        let x0: CGFloat = left + plotWidth * CGFloat(bar.start), x1: CGFloat = left + plotWidth * CGFloat(bar.end)
        let y0: CGFloat = size.height * CGFloat(1 - bar.startHeight), y1: CGFloat = size.height * CGFloat(1 - bar.endHeight)
        let right: CGFloat = max(x0 + 1, x1 - 0.5)
        var path = Path()
        path.move(to: CGPoint(x: x0, y: size.height)); path.addLine(to: CGPoint(x: x0, y: y0))
        path.addLine(to: CGPoint(x: right, y: y1)); path.addLine(to: CGPoint(x: right, y: size.height))
        path.closeSubpath()
        return path
    }

    private func drawBars(in context: inout GraphicsContext, size: CGSize, bars: [ProfileBar], segments: [ProfileSegment],
                          left: CGFloat, plotWidth: CGFloat, selected: Int?) {
        let frames = WorkoutProfileGeometry.frames(bars: bars, size: size, left: left, dashboard: dashboard)
        var outlined: [(path: Path, step: Int)] = []
        for (index, (bar, segment)) in zip(bars, segments).enumerated() {
            let path = barPath(bar, size: size, left: left, plotWidth: plotWidth)
            let done: Bool = progressSeconds.map { $0 >= segment.end } ?? false
            let dimmed: Bool = selected.map { $0 != bar.step } ?? false
            let state = WorkoutStepState.make(index: bar.step, currentStep: currentStep, count: plan.steps.count)
            let opacity: Double = state?.opacity ?? (done ? 0.4 : dimmed ? 0.6 : 1)
            let fill: Color = color(for: bar).opacity(opacity)
            if dashboard {
                var clipped = context
                clipped.clip(to: Path(roundedRect: frames[index].fill, cornerRadius: frames[index].fillCornerRadius))
                clipped.fill(path, with: .color(fill))
            } else { context.fill(path, with: .color(fill)) }
            if selected == bar.step || state == .current { outlined.append((path, bar.step)) }
        }
        // The outline is built from the same slot as the fill, inset by half the line, one shape per step.
        for step in Set(outlined.map(\.step)).sorted() {
            let own = frames.filter { $0.step == step }
            let radius: CGFloat = own.first?.outlineCornerRadius ?? 0
            let slanted: Bool = own.contains { $0.sloped }
            var bounds = Path()
            for item in outlined where item.step == step { bounds.addPath(item.path) }
            for rect in WorkoutProfileGeometry.outlines(forStep: step, in: frames) {
                var shape = Path(roundedRect: rect, cornerRadius: radius)
                if slanted { shape = shape.intersection(bounds) } // a ramp's top slopes: keep the part under its line
                context.stroke(shape, with: .color(Theme.text), style: StrokeStyle(lineWidth: WorkoutProfileGeometry.outlineLineWidth, lineJoin: .round))
            }
        }
    }

    private func drawHeartRate(in context: inout GraphicsContext, size: CGSize, total: Double, left: CGFloat, plotWidth: CGFloat) {
        guard heartRate.count >= 2 else { return }
        let readings: [Int] = heartRate.map(\.bpm)
        let bottom: Double = dashboard ? Double(max(0, (readings.min() ?? 100) - 8)) : 0
        let top: Double = dashboard ? Double((readings.max() ?? 160) + 8) : Double(max(200, readings.max() ?? 0))
        let span: Double = max(1, top - bottom)
        var line = Path()
        var previous: Double?
        var previousPoint: CGPoint?
        for point in heartRate {
            let x: CGFloat = left + plotWidth * CGFloat(min(1, max(0, point.time / total)))
            let y: CGFloat = size.height * CGFloat(1 - (Double(point.bpm) - bottom) / span)
            let p = CGPoint(x: x, y: y)
            // A gap of more than five seconds (a pause, a lost signal) breaks the line.
            if let previous, point.time - previous <= 5, let prior = previousPoint {
                if dashboard { line.addQuadCurve(to: CGPoint(x: (prior.x + p.x) / 2, y: (prior.y + p.y) / 2), control: prior) }
                else { line.addLine(to: p) }
            } else { line.move(to: p) }
            previous = point.time; previousPoint = p
        }
        if dashboard, let previousPoint { line.addLine(to: previousPoint) }
        context.stroke(line, with: .color(Theme.heart), style: StrokeStyle(lineWidth: dashboard ? 3 : 2, lineCap: .round, lineJoin: .round))
    }

    @ViewBuilder private func interactionLayer(left: CGFloat, bars: [ProfileBar]) -> some View {
        if let selectedStep {
            GeometryReader { geo in
                let plotWidth = max(1, geo.size.width - left)
                ZStack(alignment: .top) {
                    Color.clear.contentShape(Rectangle())
                        .onContinuousHover { phase in
                            switch phase {
                            case .active(let point): selectedStep.wrappedValue = step(at: point.x, left: left, plotWidth: plotWidth)
                            case .ended: selectedStep.wrappedValue = nil
                            }
                        }
                        #if os(iOS)
                        .gesture(DragGesture(minimumDistance: 0)
                            .onChanged { selectedStep.wrappedValue = step(at: $0.location.x, left: left, plotWidth: plotWidth) }
                            .onEnded { _ in selectedStep.wrappedValue = nil })
                        #endif
                    if let index = selectedStep.wrappedValue, bars.indices.contains(index) {
                        let summary = WorkoutPreview.steps(for: plan, intensity: intensity, showValues: showsValues)[index]
                        let bar = bars[index]
                        let startX = left + plotWidth * bar.start, endX = left + plotWidth * bar.end, centerX = (startX + endX) / 2
                        let alignment: Alignment = centerX < geo.size.width * 0.3 ? .leading : centerX > geo.size.width * 0.7 ? .trailing : .center
                        tooltip(summary)
                            .frame(width: geo.size.width, alignment: alignment)
                            .offset(x: alignment == .center ? centerX - geo.size.width / 2 : 0)
                            .alignmentGuide(.top) { $0[.bottom] + 4 }
                            .allowsHitTesting(false)
                    }
                }
            }
        }
    }

    private func step(at x: CGFloat, left: CGFloat, plotWidth: CGFloat) -> Int? {
        WorkoutPreview.step(atFraction: min(1, max(0, (x - left) / plotWidth)), in: plan)
    }

    private func tooltip(_ step: WorkoutStepSummary) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(step.name).ftpText(.caption, weight: .semibold)
            Text(step.valueText).ftpText(.caption).monospacedDigit().foregroundStyle(Theme.secondary)
        }
        .padding(.horizontal, Space.s).padding(.vertical, Space.xs)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 8))
        .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Theme.secondary.opacity(0.4), lineWidth: 1))
        .fixedSize()
    }

    private func color(for bar: ProfileBar) -> Color {
        guard let zone = bar.zone else { return Theme.secondary.opacity(0.35 + 0.45 * (bar.startHeight + bar.endHeight) / 2) }
        return ZonePalette.color(for: zone)
    }

    private func accessibilityValue(peak: Double, hasFTP: Bool) -> String {
        var text = "\(plan.steps.count) steps over \(Int((plan.duration / 60).rounded())) minutes, peak target \(Int(peak.rounded())) watts"
        if hasFTP, let ftp = plan.ftpWatts { text += ", \(Int((peak / ftp * 100).rounded())) percent of FTP" }
        return text
    }
}

/// A plain chart reads as one element; an interactive one lets VoiceOver swipe through its steps.
private struct ChartAccessibility: ViewModifier {
    let interactive: Bool
    let label: String
    let steps: [WorkoutStepSummary]
    func body(content: Content) -> some View {
        if interactive {
            content.accessibilityLabel("Workout profile").accessibilityValue(label)
                .accessibilityChildren {
                    VStack {
                        ForEach(steps, id: \.index) { step in Rectangle().accessibilityLabel(step.spokenText) }
                    }
                }
        } else {
            content.accessibilityElement(children: .ignore).accessibilityLabel("Workout profile").accessibilityValue(label)
        }
    }
}
