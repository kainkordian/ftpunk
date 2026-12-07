import SwiftUI
import FTPunkDomain

enum RideFigures {
    static func kilojoules(_ value: Double) -> String { "\(Int(value.rounded())) kJ" }
    static func kilometresPerHour(_ metresPerSecond: Double) -> String { String(format: "%.1f", metresPerSecond * 3.6) }
    static func kilometres(_ metres: Double) -> String { String(format: "%.2f", metres / 1000) }
    static func balance(_ left: Double) -> String { "\(Int(left.rounded())) / \(100 - Int(left.rounded()))" }
}

/// The small line above the readings: work done so far, and the switch between the main readings and the additional ones.
struct RideDashboardBar: View {
    let session: TestSession
    @Binding var showsMore: Bool

    var body: some View {
        let kilojoules = RideTrack.make(session).kilojoules
        HStack {
            Text(RideFigures.kilojoules(kilojoules)).ftpText(.footnote, weight: .semibold).monospacedDigit().foregroundStyle(Theme.secondary)
                .accessibilityLabel("\(Int(kilojoules.rounded())) kilojoules so far")
            Spacer()
            Button(showsMore ? "Main readings" : "More readings") { showsMore.toggle() }
                .ftpText(.footnote, weight: .semibold).buttonStyle(.borderless)
                .accessibilityIdentifier("dashboard-toggle")
        }
    }
}

/// The additional readings: simulated speed and distance, estimated calories, average power and, when the meter reports it, pedal balance.
struct RideExtraTiles: View {
    let session: TestSession
    var rows = false

    private struct Item: Identifiable {
        let title: String, value: String?, unit: String, symbol: String, caption: String?
        var id: String { title }
    }
    private var items: [Item] {
        let track = RideTrack.make(session)
        let speed = track.speed(at: session.samples.last?.time ?? 0)
        var result = [
            Item(title: "SPEED", value: track.points.isEmpty ? nil : RideFigures.kilometresPerHour(speed), unit: "km/h", symbol: "speedometer", caption: "Simulated"),
            Item(title: "DISTANCE", value: track.points.isEmpty ? nil : RideFigures.kilometres(track.distance), unit: "km", symbol: "road.lanes", caption: "Simulated"),
            Item(title: "CALORIES", value: track.points.isEmpty ? nil : String(Int(track.kilocalories.rounded())), unit: "kcal", symbol: "flame", caption: "Estimated"),
            Item(title: "AVG POWER", value: track.averagePower.map { String(Int($0.rounded())) }, unit: "W", symbol: "bolt", caption: nil),
        ]
        if let left = RideBalance.live(session.samples) {
            result.append(Item(title: "BALANCE", value: RideFigures.balance(left), unit: "L/R", symbol: "circle.lefthalf.filled", caption: nil))
        }
        return result
    }

    var body: some View {
        if rows {
            VStack(spacing: Space.s) {
                ForEach(items) { MetricRow(title: $0.title, value: $0.value, unit: $0.unit, symbol: $0.symbol, caption: $0.caption) }
            }
        } else {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 130), spacing: Space.m)], spacing: Space.m) {
                ForEach(items) { MetricTile(title: $0.title, value: $0.value, unit: $0.unit, symbol: $0.symbol, caption: $0.caption) }
            }
        }
    }
}

/// Reports the width of the view it is attached to, for layout decisions that depend on the window size.
struct ReadWidth: ViewModifier {
    @Binding var width: Double
    func body(content: Content) -> some View {
        content.background {
            GeometryReader { proxy in
                Color.clear
                    .onAppear { width = proxy.size.width }
                    .onChange(of: proxy.size.width) { width = $1 }
            }
        }
    }
}


struct RideOptionsMenu: View, Equatable {
    let showDebug: () -> Void
    nonisolated static func == (lhs: Self, rhs: Self) -> Bool { true }
    var body: some View {
        Menu {
            Button("Debug controls…", action: showDebug)
        } label: { Image(systemName: "ellipsis.circle").ftpText(.title3).frame(width: 44, height: 44).contentShape(Rectangle()) }
            .iconMenuStyle().accessibilityLabel("More ride options").accessibilityIdentifier("ride-options")
    }
}

extension View {
    /// An icon-only header menu. Without this, macOS draws a menu as a pop-up button that stretches across the header.
    func iconMenuStyle() -> some View {
        menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize()
    }
}


extension RideVisualInput {
    /// Reads the live ride: smoothed power, fresh cadence, the FTP the ride uses and where it is in its plan.
    @MainActor init(model: AppModel, engine: RampEngine) {
        let session = engine.session, configuration = session.configuration, now = model.elapsed
        let training = session.training
        let mode: RideVisualMode
        if training == nil { mode = .ftpTest }
        else if training?.kind == .workout { mode = .workout }
        else { mode = engine.resumeResistance != nil ? .resistance : .freeERG }
        let phaseSeconds = max(0, now - engine.phaseStartedAt)
        var ramp: Ramp?, step: Step?, target: Int?
        if training == nil {
            let rampSeconds: Double
            if engine.phase == .ramp { rampSeconds = phaseSeconds }
            else if let start = session.rampStart, let end = session.rampEnd { rampSeconds = max(0, end - start) }
            else { rampSeconds = 0 }
            ramp = Ramp(phaseSeconds: phaseSeconds, warmupSeconds: configuration.warmupSeconds, cooldownSeconds: configuration.cooldownSeconds,
                        stepSeconds: configuration.preset.stepSeconds, rampSeconds: rampSeconds, bestMinuteWatts: session.result?.bestMinutePower)
        } else if let training, let current = engine.currentStep {
            let scale = Double(engine.intensity) / 100
            func scaled(_ watts: Int) -> Double { Double(watts) * scale }
            let next = current.index + 1 < training.steps.count ? training.steps[current.index + 1] : nil
            step = Step(index: current.index, count: training.steps.count, startWatts: scaled(current.step.watts),
                        endWatts: scaled(current.step.endWatts ?? current.step.watts), seconds: current.step.seconds, remaining: current.remaining,
                        next: next.map { Step.Next(seconds: $0.seconds, startWatts: scaled($0.watts), endWatts: scaled($0.endWatts ?? $0.watts)) })
        }
        if mode == .freeERG { target = engine.targetPower ?? engine.resumeTarget }
        if mode == .resistance { target = engine.resumeResistance }
        self.init(mode: mode, phase: engine.phase, power: RideVisualSmoothing.power(session.samples, now: now),
                  cadence: engine.lastCadence.flatMap { now - $0.time <= 2 ? $0.rpm : nil },
                  cadenceAvailable: configuration.resolvedCadenceSource != .unavailable,
                  ftp: training?.ftpWatts ?? configuration.priorFTP?.watts, playbackSpeed: model.demoMode ? model.mockSpeed : 1,
                  ramp: ramp, step: step, target: target, weightKG: configuration.weightKG,
                  sprintPower: RideVisualSmoothing.sprintPower(session.samples, now: now),
                  sprintPeak: RideVisualSmoothing.sprintPeak(session.samples, now: now))
    }
}
