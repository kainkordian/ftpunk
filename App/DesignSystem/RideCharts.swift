import SwiftUI
import Charts
import FTPunkDomain

/// What a finished ride shows: the figures, then recorded power with its target, then heart rate when it was recorded.
struct RideCharts: View {
    let session: TestSession
    private var hasHeartRate: Bool { session.samples.contains { $0.heartRate != nil } }
    private var hasTarget: Bool { !TargetSeries.make(session).isEmpty }
    @State private var hover = RideChartHover()

    var body: some View {
        VStack(alignment: .leading, spacing: Space.s) {
            ResultPowerChart(session: session, hover: hover)
            legend
            if hasHeartRate { RideHeartRateChart(session: session, hover: hover) }
            if let hrv = HeartRateVariability.make(session), hrv.alpha1.count >= 2 { RideAlphaChart(session: session, hrv: hrv, hover: hover) }
            if let balance = RideBalance.make(session), balance.series().count >= 2 { RideBalanceChart(balance: balance, session: session, hover: hover) }
        }
    }

    private var legend: some View {
        HStack(spacing: Space.m) {
            swatch("Power", color: Theme.accent, dashed: false)
            if hasTarget { swatch("Target", color: .primary.opacity(0.75), dashed: true) }
            if hasHeartRate { swatch("Heart rate", color: Theme.heart, dashed: false) }
        }
        .ftpText(.caption).foregroundStyle(Theme.secondary).accessibilityHidden(true)
    }
    private func swatch(_ title: String, color: Color, dashed: Bool) -> some View {
        HStack(spacing: 4) {
            Path { $0.move(to: CGPoint(x: 0, y: 5)); $0.addLine(to: CGPoint(x: 18, y: 5)) }
                .stroke(color, style: StrokeStyle(lineWidth: 2.25, dash: dashed ? [4, 3] : [])).frame(width: 18, height: 10)
            Text(title)
        }
    }
}

struct RideHeartRateChart: View {
    let session: TestSession
    var hover: RideChartHover?
    private struct Point: Identifiable { let id: Int; let time: Double; let bpm: Int; let segment: Int }
    private var points: [Point] {
        var result: [Point] = [], segment = 0, previous: Double?
        for (index, sample) in session.samples.enumerated() {
            guard let bpm = sample.heartRate, bpm > 0 else { continue }
            if let previous, sample.time - previous > 5 { segment += 1 }
            result.append(Point(id: index, time: sample.time, bpm: bpm, segment: segment)); previous = sample.time
        }
        return result
    }

    var body: some View {
        let summary = RideSummary.make(session)
        Chart(points) { point in
            LineMark(x: .value("Minutes", point.time / 60), y: .value("Heart rate", point.bpm), series: .value("Continuous signal", "h\(point.segment)"))
                .foregroundStyle(Theme.heart).lineStyle(StrokeStyle(lineWidth: 2, lineJoin: .round))
        }
        .chartYScale(domain: .automatic(includesZero: false))
        .chartXAxisLabel { Text("Minutes").foregroundStyle(Theme.secondary) }
        .chartYAxisLabel { Text("bpm").foregroundStyle(Theme.secondary) }
        .chartXAxis { axis }.chartYAxis { axis }
        .chartOverlay { proxy in if let hover { RideChartHoverOverlay(proxy: proxy, session: session, hover: hover, chart: "heart") } }
        .frame(height: 130)
        .accessibilityLabel("Recorded heart rate over time")
        .accessibilityValue(Self.heartRateSummary(summary))
    }
    private static func heartRateSummary(_ summary: RideSummary) -> String {
        guard let average: Double = summary.averageHeartRate else { return "" }
        var text: String = "Average " + String(Int(average.rounded())) + " beats per minute"
        if let maximum: Int = summary.maximumHeartRate { text += ", maximum " + String(maximum) }
        return text
    }
    private var axis: some AxisContent {
        AxisMarks { _ in
            AxisGridLine().foregroundStyle(Theme.secondary.opacity(0.25))
            AxisTick().foregroundStyle(Theme.secondary)
            AxisValueLabel().foregroundStyle(Theme.secondary)
        }
    }
}

/// DFA α1 of the beat-to-beat intervals in two-minute windows, with the usual threshold lines: about 0.75 near the
/// aerobic threshold and 0.5 near the anaerobic one. The lines are population values, not this rider's measured thresholds.
struct RideAlphaChart: View {
    let session: TestSession
    let hrv: HeartRateVariability.Result
    var hover: RideChartHover?
    private let color = Color.purple

    var body: some View {
        let peak = max(1.6, hrv.alpha1.map(\.alpha1).max() ?? 0)
        let end = RideChartDomain.end(session: session)
        VStack(alignment: .leading, spacing: Space.xs) {
            HStack(spacing: Space.m) {
                Text("HRV · DFA α1").ftpText(.caption, weight: .bold).foregroundStyle(Theme.secondary)
                Spacer()
                Text("0.75 ≈ aerobic threshold · 0.5 ≈ anaerobic").ftpText(.caption).foregroundStyle(Theme.secondary)
            }
            Chart {
                RuleMark(y: .value("Aerobic threshold", 0.75)).foregroundStyle(Theme.secondary).lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 3]))
                RuleMark(y: .value("Anaerobic threshold", 0.5)).foregroundStyle(Theme.secondary.opacity(0.6)).lineStyle(StrokeStyle(lineWidth: 1, dash: [2, 3]))
                ForEach(Array(hrv.alpha1.enumerated()), id: \.offset) { index, point in
                    LineMark(x: .value("Minutes", point.time / 60), y: .value("DFA alpha 1", point.alpha1), series: .value("Part", "a\(segment(index))"))
                        .foregroundStyle(color).lineStyle(StrokeStyle(lineWidth: 2, lineJoin: .round))
                }
            }
            .chartXScale(domain: 0...(end / 60))
            .chartYScale(domain: 0...(peak * 1.05))
            .chartXAxisLabel { Text("Minutes").foregroundStyle(Theme.secondary) }
            .chartXAxis { axis }.chartYAxis { axis }
            .chartOverlay { proxy in if let hover { RideChartHoverOverlay(proxy: proxy, session: session, hover: hover, chart: "alpha") } }
            .frame(height: 120)
            .accessibilityLabel("Heart-rate variability, DFA alpha 1, over time")
            .accessibilityValue(String(format: "From %.2f to %.2f", hrv.alpha1.map(\.alpha1).min() ?? 0, hrv.alpha1.map(\.alpha1).max() ?? 0))
        }
    }

    /// Windows dropped for artifacts or pauses break the line instead of joining across them.
    private func segment(_ index: Int) -> Int {
        var segment = 0
        for i in stride(from: 1, through: index, by: 1) where hrv.alpha1[i].time - hrv.alpha1[i - 1].time > HeartRateVariability.stepSeconds + 1 { segment += 1 }
        return segment
    }
    private var axis: some AxisContent {
        AxisMarks { _ in
            AxisGridLine().foregroundStyle(Theme.secondary.opacity(0.25))
            AxisTick().foregroundStyle(Theme.secondary)
            AxisValueLabel().foregroundStyle(Theme.secondary)
        }
    }
}

/// Left/right balance as a diverging chart around an even 50 %: the left leg's share above the line, the right leg's below, smoothed over 30 seconds.
struct RideBalanceChart: View {
    let balance: RideBalance
    var session: TestSession?
    var hover: RideChartHover?
    @Environment(\.colorScheme) private var colorScheme
    private var leftColor: Color { colorScheme == .dark ? Color(red: 0.145, green: 0.416, blue: 0.749) : Color(red: 0.165, green: 0.471, blue: 0.839) }
    private var rightColor: Color { colorScheme == .dark ? Color(red: 0.851, green: 0.349, blue: 0.149) : Color(red: 0.922, green: 0.408, blue: 0.204) }

    var body: some View {
        let points = balance.series(), reach = RideBalance.axisReach(points)
        let left = Int(balance.left.rounded())
        VStack(alignment: .leading, spacing: Space.xs) {
            HStack(spacing: Space.m) {
                Text("Pedal balance").ftpText(.caption, weight: .bold).foregroundStyle(Theme.secondary)
                Spacer()
                key("Left \(left) %", color: leftColor)
                key("Right \(100 - left) %", color: rightColor)
            }
            Chart {
                ForEach(points, id: \.time) { point in marks(point) }
                RuleMark(y: .value("Even", 50.0)).foregroundStyle(Theme.secondary).lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 3]))
            }
            .chartXScale(domain: 0...((session.map { RideChartDomain.end(session: $0) } ?? max(1, points.last?.time ?? 0)) / 60))
            .chartYScale(domain: (50 - reach)...(50 + reach))
            .chartXAxisLabel { Text("Minutes").foregroundStyle(Theme.secondary) }
            .chartXAxis {
                AxisMarks { _ in
                    AxisGridLine().foregroundStyle(Theme.secondary.opacity(0.25))
                    AxisTick().foregroundStyle(Theme.secondary)
                    AxisValueLabel().foregroundStyle(Theme.secondary)
                }
            }
            .chartYAxis {
                AxisMarks(values: [50 - reach, 50, 50 + reach]) { value in
                    AxisGridLine().foregroundStyle(Theme.secondary.opacity(0.25))
                    AxisValueLabel { Text(Self.label(value.as(Double.self) ?? 50)).foregroundStyle(Theme.secondary) }
                }
            }
            .chartOverlay { proxy in if let hover, let session { RideChartHoverOverlay(proxy: proxy, session: session, hover: hover, chart: "balance") } }
            .frame(height: 130)
            .accessibilityLabel("Pedal balance over time")
            .accessibilityValue("Left \(left) percent, right \(100 - left) percent overall")
        }
    }

    @ChartContentBuilder private func marks(_ point: RideBalance.Point) -> some ChartContent {
        let minutes: Double = point.time / 60
        AreaMark(x: .value("Minutes", minutes), yStart: .value("Even", 50.0), yEnd: .value("Left", max(point.left, 50.0)), series: .value("Part", "L\(point.segment)"))
            .foregroundStyle(leftColor.opacity(0.6))
        AreaMark(x: .value("Minutes", minutes), yStart: .value("Even", 50.0), yEnd: .value("Right", min(point.left, 50.0)), series: .value("Part", "R\(point.segment)"))
            .foregroundStyle(rightColor.opacity(0.6))
        LineMark(x: .value("Minutes", minutes), y: .value("Left share", point.left), series: .value("Part", "B\(point.segment)"))
            .foregroundStyle(.primary).lineStyle(StrokeStyle(lineWidth: 2, lineJoin: .round))
    }

    private func key(_ title: String, color: Color) -> some View {
        HStack(spacing: 4) {
            RoundedRectangle(cornerRadius: 2).fill(color).frame(width: 12, height: 12)
            Text(title).ftpText(.caption).foregroundStyle(Theme.secondary).monospacedDigit()
        }
    }
    private static func label(_ value: Double) -> String {
        value > 50 ? "L \(Int(value))" : value < 50 ? "R \(Int(100 - value))" : "50"
    }
}

/// Average and normalized power, heart rate and cadence for a finished ride. Figures that were not recorded are left out.
struct RideSummaryCard: View {
    let session: TestSession
    private func energyItems(_ summary: RideSummary) -> [(String, String)] {
        var items: [(String, String)] = []
        if let kilojoules = summary.kilojoules { items.append(("Energy", RideFigures.kilojoules(kilojoules))) }
        if let kilocalories = summary.kilocalories { items.append(("Estimated calories", "\(Int(kilocalories.rounded())) kcal")) }
        if let distance = summary.distance { items.append(("Simulated distance", "\(RideFigures.kilometres(distance)) km")) }
        if let left = summary.leftBalance { items.append(("Left / right", "\(RideFigures.balance(left)) %")) }
        if let hrv = HeartRateVariability.make(session), let rmssd = hrv.rmssd {
            items.append(("HRV (RMSSD)", String(format: "%.1f ms", rmssd)))
            if hrv.artifactShare >= 0.01 { items.append(("Beat artifacts", String(format: "%.1f %%", hrv.artifactShare * 100))) }
        }
        return items
    }
    var body: some View {
        let summary = RideSummary.make(session)
        let showsPower = session.training?.resistance == nil
        let items: [(String, String)] = [
            ("Time", DurationFormat.clock(summary.duration)),
            showsPower ? summary.averagePower.map { ("Average power", "\(Int($0.rounded())) W") } : nil,
            showsPower ? summary.normalizedPower.map { ("Normalized power", "\(Int($0.rounded())) W") } : nil,
            showsPower ? summary.trainerAveragePower.map { ("Trainer avg power", "\(Int($0.rounded())) W") } : nil,
            showsPower ? summary.trainerNormalizedPower.map { ("Trainer NP", "\(Int($0.rounded())) W") } : nil,
            summary.averageHeartRate.map { ("Average heart rate", "\(Int($0.rounded())) bpm") },
            summary.maximumHeartRate.map { ("Max heart rate", "\($0) bpm") },
            summary.averageCadence.map { ("Average cadence", "\(Int($0.rounded())) rpm") },
        ].compactMap { $0 }
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 140), alignment: .leading)], alignment: .leading, spacing: Space.m) {
            ForEach(items + energyItems(summary), id: \.0) { title, value in
                VStack(alignment: .leading, spacing: 2) {
                    Text(title.uppercased()).ftpText(.caption2, weight: .bold).foregroundStyle(title.lowercased().contains("heart") ? Theme.heart : Theme.secondary)
                    Text(value).ftpText(.title3, weight: .bold).monospacedDigit().foregroundStyle(title.lowercased().contains("heart") ? Theme.heart : Color.primary)
                }
                .accessibilityElement(children: .combine)
            }
        }
        .padding(Space.l).frame(maxWidth: .infinity, alignment: .leading).ftpCard(fill: 0.05)
        .accessibilityIdentifier("ride-summary")
    }
}

/// The live "Power over time" chart in the cockpit, as in the web app: measured power over the last ten minutes with the
/// target as a dashed line. It reads the running session, so it follows the ride.
struct LivePowerChart: View {
    let session: TestSession
    var showsHeartRate = false
    var compact = false
    private static let window = 600.0
    private struct Point: Identifiable { let id: Int; let time: Double; let power: Double; let segment: Int }

    var body: some View {
        Group { if compact { stripPlot } else { fullChart } }
    }
    private var fullChart: some View {
        let end = max(60, session.samples.last?.time ?? 0), start = max(0, end - Self.window)
        let points = visiblePoints(from: start)
        let targets = TargetSeries.make(session, from: start)
        let peak = max(200, points.map(\.power).max() ?? 0, targets.map(\.watts).max() ?? 0)
        return VStack(alignment: .leading, spacing: Space.s) {
            if !compact { HStack {
                Text("Power over time").ftpText(.headline)
                Spacer()
                Text("Last 10 minutes").ftpText(.caption).foregroundStyle(Theme.secondary)
            }
            }
            Chart {
                ForEach(points) { point in
                    LineMark(x: .value("Minutes", point.time / 60), y: .value("Measured power", point.power), series: .value("Continuous signal", "p\(point.segment)"))
                        .foregroundStyle(Theme.accent).lineStyle(StrokeStyle(lineWidth: 2.25, lineJoin: .round))
                }
                ForEach(Array(targets.enumerated()), id: \.offset) { _, point in
                    LineMark(x: .value("Minutes", point.time / 60), y: .value("Target power", point.watts), series: .value("Continuous signal", "t\(point.segment)"))
                        .foregroundStyle(.primary.opacity(0.75)).lineStyle(StrokeStyle(lineWidth: 1.75, lineJoin: .round, dash: [5, 3]))
                }
            }
            .chartOverlay { proxy in
                GeometryReader { geo in
                    Path { path in
                        guard showsHeartRate else { return }
                        var previous: Double?
                        let plot = proxy.plotFrame.map { geo[$0] } ?? CGRect(origin: .zero, size: geo.size)
                        for sample in session.samples where sample.time >= start {
                            guard let bpm = sample.heartRate, let x = proxy.position(forX: sample.time / 60) else { continue }
                            let point = CGPoint(x: plot.minX + x, y: plot.minY + plot.height * (1 - min(1, Double(bpm) / 220)))
                            if let previous, sample.time - previous <= 5 { path.addLine(to: point) } else { path.move(to: point) }
                            previous = sample.time
                        }
                    }.stroke(Theme.heart, lineWidth: 2)
                }.allowsHitTesting(false)
            }
            .chartXScale(domain: (start / 60)...(end / 60))
            .chartYScale(domain: 0...(peak * 1.15))
            .chartXAxis { axis }.chartYAxis { axis }
            .chartYAxisLabel { Text(showsHeartRate ? "W · HR 0–220 bpm" : "W").foregroundStyle(Theme.secondary) }
            .frame(height: compact ? nil : 160).frame(maxHeight: compact ? .infinity : nil)
            .accessibilityLabel(targets.isEmpty ? "Measured power over the last ten minutes" : "Measured power over the last ten minutes, with the target power")
            .accessibilityIdentifier("live-power-chart")
        }
        .padding(compact ? 0 : Space.m)
        .background(compact ? Color.clear : Theme.surface, in: RoundedRectangle(cornerRadius: 12))
    }

    /// The dashboard strip is a plot, without axes or a second title taking its height.
    private var stripPlot: some View {
        let end = max(60, session.samples.last?.time ?? 0), start = max(0, end - Self.window)
        let points = visiblePoints(from: start)
        let targets = TargetSeries.make(session, from: start)
        let heart = session.samples.filter { $0.time >= start && $0.heartRate != nil }
        let powers = points.map(\.power) + targets.map(\.watts)
        let low = max(0, (powers.min() ?? 0) - 20), high = max(low + 40, (powers.max() ?? 200) + 20)
        let lowHR = Double(max(0, (heart.compactMap(\.heartRate).min() ?? 100) - 8))
        let highHR = Double((heart.compactMap(\.heartRate).max() ?? 160) + 8)
        return Canvas { context, size in
            func line(_ values: [(Double, Double, Int)], low: Double, high: Double, color: Color, dashed: Bool = false) {
                var path = Path(), previous: (Double, CGPoint, Int)?
                for (time, value, segment) in values {
                    let p = CGPoint(x: size.width * (time - start) / max(1, end - start), y: size.height * (1 - (value - low) / max(1, high - low)))
                    if let prior = previous, prior.2 == segment, time - prior.0 <= (dashed ? end - start + 1 : 5) {
                        if dashed { path.addLine(to: p) }
                        else { path.addQuadCurve(to: CGPoint(x: (prior.1.x + p.x)/2, y: (prior.1.y + p.y)/2), control: prior.1) }
                    } else { path.move(to: p) }
                    previous = (time, p, segment)
                }
                if let previous { path.addLine(to: previous.1) }
                context.stroke(path, with: .color(color), style: StrokeStyle(lineWidth: dashed ? 2 : 3, lineCap: .round, lineJoin: .round, dash: dashed ? [5, 3] : []))
            }
            line(targets.map { ($0.time, $0.watts, $0.segment) }, low: low, high: high, color: RideStyle.dim, dashed: true)
            line(points.map { ($0.time, $0.power, $0.segment) }, low: low, high: high, color: RideStyle.lime)
            if showsHeartRate { line(heart.map { ($0.time, Double($0.heartRate ?? 0), 0) }, low: lowHR, high: highHR, color: RideStyle.heart) }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Last ten minutes: power, dashed target and heart rate, each on its own scale")
        .accessibilityIdentifier("live-power-chart")
    }

    private func visiblePoints(from start: Double) -> [Point] {
        var result: [Point] = [], segment = 0, previous: Double?
        for (index, sample) in session.samples.enumerated() where sample.time >= start {
            guard let power = sample.power, power.isFinite else { continue }
            if let previous, sample.time - previous > 2 { segment += 1 }
            result.append(Point(id: index, time: sample.time, power: power, segment: segment)); previous = sample.time
        }
        return result
    }

    private var axis: some AxisContent {
        AxisMarks { _ in
            AxisGridLine().foregroundStyle(Theme.secondary.opacity(0.25))
            AxisTick().foregroundStyle(Theme.secondary)
            AxisValueLabel().foregroundStyle(Theme.secondary)
        }
    }
}
