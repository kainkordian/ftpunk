import Foundation
import Testing
import FTPunkDomain
import FTPunkDevices

private struct TrainingNoise {
    private var state: UInt64 = 0x9E3779B97F4A7C15
    mutating func next(_ amplitude: Double) -> Double {
        state = state &* 6364136223846793005 &+ 1442695040888963407
        return (Double(state >> 11) / Double(1 << 53) * 2 - 1) * amplitude
    }
}

@Test func trainingMatcherMeetsLongWorkoutTargetsWithNoisySuitoReadings() throws {
    let range = try SupportedPowerRange(minimum: 0, maximum: 1000, increment: 1)
    var matcher = PowerMatcher(tuning: .training), warmth = TrainerWarmth(), noise = TrainingNoise()
    var command = 0, delivered = 0.0
    var warmupChanges = 0, totals = Array(repeating: 0.0, count: 7), counts = Array(repeating: 0, count: 7)
    var firstWork = Array(repeating: 0.0, count: 3)
    for second in 0..<3480 {
        let step = second < 600 ? 0 : 1 + (second - 600) / 960 * 2 + ((second - 600) % 960 >= 720 ? 1 : 0)
        let target = step == 0 ? 147 : step.isMultiple(of: 2) ? 122 : 220
        // True meter = 1.2 × trainer - 34, with a 1.5-second trainer response.
        let demand = max(0, 1.2 * Double(command) - 34)
        delivered += (demand - delivered) * (1 - exp(-1 / 1.5))
        let report = max(0, (delivered + 34) / 1.2 + noise.next(11))
        let trainer = PowerSample(time: Double(second), watts: report)
        warmth.add(trainer)
        let previous = command
        command = matcher.command(target: target, meter: .init(time: Double(second), watts: delivered + noise.next(4)), trainer: trainer,
                                  cadence: 90, at: Double(second), range: range, warmth: warmth)
        if second > 0 && second < 600 && command != previous { warmupChanges += 1 }
        totals[step] += delivered; counts[step] += 1
        if step > 0 && !step.isMultiple(of: 2) && (second - 600) % 960 < 15 { firstWork[(step - 1) / 2] += delivered / 15 }
    }
    let averages = totals.indices.map { totals[$0] / Double(counts[$0]) }
    print("[training matching] means \(averages), first15 \(firstWork), fade \(matcher.fadeSeconds) s, warmup changes \(warmupChanges), gain \(matcher.gain), offset \(matcher.offset)")
    #expect(matcher.fadeSeconds < 30)
    #expect(warmupChanges <= 25)
    for index in [1, 3, 5] { #expect(abs(averages[index] - 220) <= 220 * 0.01) }
    for index in [2, 4, 6] { #expect(abs(averages[index] - 122) <= 122 * 0.02) }
    for value in firstWork { #expect(abs(value - 220) <= 220 * 0.04) }
}

@Test func trainingSteadyLevelFreezesGainAndItsVarianceButKeepsLearningOffset() throws {
    let range = try SupportedPowerRange(minimum: 0, maximum: 1000, increment: 1)
    var matcher = PowerMatcher(tuning: .training)
    let warmth = TrainerWarmth(kilojoules: 200)
    var command = 200
    for second in 0...30 {
        let reported = Double(command)
        command = matcher.command(target: 200, meter: .init(time: Double(second), watts: reported * 0.95), trainer: .init(time: Double(second), watts: reported), cadence: 90, at: Double(second), range: range, warmth: warmth)
    }
    let gain = matcher.gain, variance = matcher.covariance.gain, offset = matcher.offset
    for second in 31...90 {
        let reported = Double(command)
        command = matcher.command(target: 200, meter: .init(time: Double(second), watts: reported * 0.94), trainer: .init(time: Double(second), watts: reported), cadence: 90, at: Double(second), range: range, warmth: warmth)
    }
    #expect(matcher.gain == gain && matcher.covariance.gain == variance)
    #expect(matcher.offset != offset)
}

@Test func trainingFadeIsHeldWithinEightSecondsAndLoadNeverRisesDuringHold() throws {
    let range = try SupportedPowerRange(minimum: 0, maximum: 1000, increment: 1)
    var matcher = PowerMatcher(tuning: .training), warmth = TrainerWarmth(kilojoules: 200)
    var command = 220, delivered = 220.0, firstHold: Int?, heldCommand: Int?
    for second in 0..<160 {
        let cadence = second < 100 ? 90.0 : max(50, 70 - Double(second - 100) * 2)
        let demand = Double(command) * min(1, cadence / 70)
        delivered += (demand - delivered) * (1 - exp(-1 / 1.5))
        let trainer = PowerSample(time: Double(second), watts: delivered)
        warmth.add(trainer)
        command = matcher.command(target: 220, meter: .init(time: Double(second), watts: delivered * 0.96), trainer: trainer, cadence: cadence, at: Double(second), range: range, warmth: warmth)
        if matcher.isFading {
            firstHold = firstHold ?? second
            if let heldCommand { #expect(command <= heldCommand) }
            heldCommand = command
        }
    }
    print("[training fading] first hold \(String(describing: firstHold)), onset 100 s")
    #expect(try #require(firstHold) <= 108)
    _ = matcher.command(target: 122, meter: .init(time: 160, watts: 120), trainer: .init(time: 160, watts: 120), cadence: 80, at: 160, range: range, warmth: warmth)
    #expect(!matcher.isFading)
}

@Test func trainingMatchingLogPairsAreThrottledAndStepSummariesUseRampFormat() {
    let snapshot = PowerMatchingSnapshot(gain: 1.2, offset: -34, warmth: 72, fadeSeconds: 45, measurements: 100)
    let summary = PowerMatchingLog.summary(snapshot, label: "step 2")
    #expect(summary == "Power matching (step 2): gain 1.200, offset -34.0 W, trainer warmth 72 kJ, fade guard 45 s, 100 measurements")
    var log = TrainingMatchingLog()
    func update(_ log: inout TrainingMatchingLog, _ time: Double, _ fading: Bool, _ step: String = "2") -> [String] {
        log.update(step: step, label: "step \(step)", snapshot: snapshot, fading: fading, command: 103, at: time)
    }
    #expect(update(&log, 0, false) == [summary])
    #expect(update(&log, 1, false).isEmpty)
    #expect(update(&log, 10, true) == ["Fade guard holding at 103 W"])
    #expect(update(&log, 55, false) == ["Fade guard held 45 s at 103 W"])
    #expect(update(&log, 56, true) == ["Fade guard holding at 103 W"])
    #expect(update(&log, 57, false) == ["Fade guard held 1 s at 103 W"])
    #expect(update(&log, 58, true).isEmpty)
    #expect(update(&log, 59, false).isEmpty)
    #expect(update(&log, 60, false, "3").count == 1)
    #expect(update(&log, 86, true, "3") == ["Fade guard holding at 103 W"])
}
