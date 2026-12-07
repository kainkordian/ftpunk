import Foundation
import Testing
import FTPunkDomain

// Plan 14, step 2: an interrupted workout or free ride waits for the rider; the FTP test ends as before.

private func workoutConfig() throws -> SessionConfiguration {
    try SessionConfiguration(warmupSeconds: 0, riderID: RiderProfile.legacyID, powerSource: .trainer, cadenceSource: .trainer)
}
private func plan() throws -> TrainingPlan {
    try TrainingPlan(kind: .workout, name: "Two steps", ftpWatts: 200, steps: [.init("Tempo", seconds: 60, watts: 100), .init("Hard", seconds: 60, watts: 150)])
}
/// A workout riding for `seconds` with a fresh sample every second.
private func riding(for seconds: Int, training: TrainingPlan? = nil) throws -> RideEngine {
    var e = RideEngine(configuration: try workoutConfig(), training: try training ?? plan())
    for t in 0...seconds { e.receive(RideSample(time: Double(t), power: 100, cadence: 90)); e.tick(at: Double(t)) }
    return e
}
/// Runs a mutating engine call outside the `#expect` macro, which only sees its operands as immutable.
private func did(_ body: () -> Bool) -> Bool { body() }
private func pedal(_ e: inout RideEngine, from start: Double, to end: Double) {
    var t = start
    while t <= end { e.receive(RideSample(time: t, power: 100, cadence: 90)); t += 1 }
    e.tick(at: end)
}

@Test func aWorkoutLetsReadingsQueuedBehindAnAppStallArriveBeforeCallingThemStale() throws {
    // Ride of 2026-12-05: every sensor stalled for ~1.8 s together and arrived just after the tick that paused the workout.
    var e = try riding(for: 10)
    e.tick(at: 12.5)
    #expect(e.phase == .riding)
    e.receive(RideSample(time: 12.5, power: 100, cadence: 90)); e.tick(at: 12.75)
    #expect(e.phase == .riding)
    e.tick(at: 13); e.tick(at: 14); e.tick(at: 14.75) // without new readings the next regular tick pauses
    #expect(e.phase == .paused && e.pauseReason == .staleData)
}

@Test func stalePowerPausesAWorkoutAndResumingContinuesTheSameSecond() throws {
    var e = try riding(for: 10)
    #expect(e.phase == .riding && e.trainingElapsed == 10)
    e.tick(at: 11); e.tick(at: 12); #expect(e.phase == .riding) // up to two seconds without a reading is fine
    e.tick(at: 12.5)
    #expect(e.phase == .paused && e.pauseReason == .staleData)
    #expect(e.session.outcome == nil && e.session.endedAtOffset == nil && e.session.endReason == nil)
    #expect(e.targetPower == nil)
    e.tick(at: 40) // nothing advances while it waits, and there is no time-out
    #expect(e.phase == .paused && e.trainingElapsed == 12.5)
    #expect(!e.canResume(at: 40))
    pedal(&e, from: 40, to: 41)
    #expect(did { e.resume(at: 41) })
    #expect(e.phase == .riding && e.pauseReason == nil)
    #expect(e.trainingElapsed == 12.5 && e.currentStep?.index == 0)
    #expect(e.currentStep.map { abs($0.remaining - 47.5) < 1e-9 } == true)
    let messages = e.session.events.map(\.message)
    #expect(messages.contains("Training paused; trainer release requested"))
    #expect(messages.contains("Paused: Power from the selected source is no longer fresh."))
    #expect(messages.contains("Training resumed"))
}

@Test func aSchedulingGapPausesAtTheLastTickAndTheClockDoesNotCountTheGap() throws {
    var e = try riding(for: 5)
    e.tick(at: 9) // the Mac slept: more than three seconds since the last tick
    #expect(e.phase == .paused && e.pauseReason == .schedulingGap)
    #expect(e.session.outcome == nil)
    #expect(e.trainingElapsed == 5)
    #expect(e.session.events.contains { $0.message == "Paused: Workout scheduling was interrupted." })
    pedal(&e, from: 70, to: 71)
    #expect(did { e.resume(at: 71) })
    #expect(e.trainingElapsed == 5 && e.currentStep?.index == 0)
    // Riding on from there advances the clock again.
    for t in 72...75 { e.receive(RideSample(time: Double(t), power: 100, cadence: 90)); e.tick(at: Double(t)) }
    #expect(e.phase == .riding && abs(e.trainingElapsed - 9) < 1e-9)
}

@Test func aLostDevicePausesAWorkoutOnceAndKeepsItsReasonUntilResumed() throws {
    var e = try riding(for: 20)
    #expect(did { e.pause(at: 20.5, reason: .deviceLost, detail: "Assioma DUO lost, reconnecting…") })
    #expect(e.phase == .paused && e.pauseReason == .deviceLost && e.session.outcome == nil)
    #expect(e.session.events.map(\.message).contains("Paused: Assioma DUO lost, reconnecting…"))
    // A second drop while paused does not pause again and does not change the reason.
    #expect(!did { e.pause(at: 21, reason: .trainerError, detail: "again") })
    #expect(e.pauseReason == .deviceLost)
    pedal(&e, from: 30, to: 31)
    #expect(did { e.resume(at: 31) })
    #expect(e.trainingElapsed == 20.5 && e.pauseReason == nil)
}

@Test func theRidersOwnPausesKeepTheirPlainReasonsAndWriteNoExtraLine() throws {
    var e = try riding(for: 5)
    #expect(did { e.pause(at: 5) })
    #expect(e.pauseReason == .manual)
    #expect(!e.session.events.contains { $0.message.hasPrefix("Paused:") })
    pedal(&e, from: 9, to: 10); #expect(did { e.resume(at: 10) })
    #expect(did { e.pause(at: 11, reason: .automatic) }); #expect(e.pauseReason == .automatic)
    #expect(!e.session.events.contains { $0.message.hasPrefix("Paused:") })
}

@Test func aFreeRideAndAWorkoutThatHasNotStartedPedallingAlsoWait() throws {
    var free = RideEngine(configuration: try workoutConfig(), training: try .freeRide(watts: 120))
    for t in 0...4 { free.receive(RideSample(time: Double(t), power: 100, cadence: 90)); free.tick(at: Double(t)) }
    free.tick(at: 20) // gap
    #expect(free.phase == .paused && free.pauseReason == .schedulingGap)
    // Before the first crank turn nothing has started yet; a lost device pauses the waiting.
    var waiting = RideEngine(configuration: try workoutConfig(), training: try plan())
    #expect(did { waiting.pause(at: 3, reason: .deviceLost, detail: nil) })
    #expect(waiting.phase == .paused && waiting.session.events.contains { $0.message == "Paused: A device was lost" })
    waiting.receive(RideSample(time: 10, power: 100, cadence: 90))
    #expect(did { waiting.resume(at: 10) } && waiting.phase == .waiting)
}

@Test func theFTPTestStillEndsOnStalePowerAGapAndAPauseRequest() throws {
    func ramp() throws -> RideEngine {
        var e = RideEngine(configuration: try SessionConfiguration(warmupSeconds: 0))
        for t in 0...5 { e.receive(RideSample(time: Double(t), power: 200, cadence: 90)); e.tick(at: Double(t)) }
        return e
    }
    var stale = try ramp()
    #expect(stale.phase == .ramp)
    stale.tick(at: 7.5)
    #expect(stale.phase == .interrupted && stale.session.outcome == .interrupted && stale.session.result == nil)
    #expect(stale.session.endReason == "Power from the selected source is no longer fresh.")
    var gap = try ramp()
    gap.tick(at: 10)
    #expect(gap.phase == .interrupted && gap.session.endReason == "Workout scheduling was interrupted.")
    var pausing = try ramp()
    #expect(!did { pausing.pause(at: 6, reason: .deviceLost, detail: "x") }) // a test cannot be paused
    #expect(pausing.phase == .ramp && pausing.pauseReason == nil)
    // The warm-up of the test is unchanged too.
    var warmup = RideEngine(configuration: try SessionConfiguration(warmupSeconds: 60))
    for t in 0...5 { warmup.receive(RideSample(time: Double(t), power: 120, cadence: 90)); warmup.tick(at: Double(t)) }
    #expect(warmup.phase == .warmup)
    warmup.tick(at: 20)
    #expect(warmup.phase == .interrupted)
}

@Test func whatADeviceDropDoesDependsOnTheRideAndItsPhase() {
    func action(_ plan: Bool, _ phase: WorkoutPhase, _ reason: PauseReason = .deviceLost) -> InterruptionAction {
        InterruptionPolicy.action(for: reason, hasTrainingPlan: plan, phase: phase)
    }
    // Workouts and free rides (a session with a training plan): pause, or only note it when already paused.
    #expect(action(true, .riding) == .pause(.deviceLost))
    #expect(action(true, .riding, .trainerError) == .pause(.trainerError))
    #expect(action(true, .waiting) == .pause(.deviceLost))
    #expect(action(true, .paused) == .logOnly)
    // The FTP test: warm-up, ramp and cooldown end as they do today.
    for phase in [WorkoutPhase.waiting, .warmup, .ramp, .cooldown] { #expect(action(false, phase) == .interrupt) }
    #expect(action(false, .paused) == .interrupt)
    // Nothing is running.
    for phase in [WorkoutPhase.completed, .interrupted] { #expect(action(true, phase) == .ignore && action(false, phase) == .ignore) }
}

@Test func pauseReasonsHaveWordsForThePanelAndTheLog() {
    #expect(PauseReason.allCases.filter(\.isInterruption) == [.deviceLost, .staleData, .schedulingGap, .trainerError])
    #expect(PauseReason.manual.resumesAutomatically == false)
    #expect(PauseReason.automatic.resumesAutomatically && PauseReason.deviceLost.resumesAutomatically)
    #expect(PauseReason.manual.eventText(detail: "x") == nil && PauseReason.automatic.eventText(detail: nil) == nil)
    #expect(PauseReason.staleData.eventText(detail: nil) == "Paused: No power from the selected source")
    #expect(PauseReason.trainerError.eventText(detail: "  ") == "Paused: The trainer reported a problem")
    #expect(InterruptionPolicy.panelText(reason: .deviceLost, deviceName: "Assioma DUO", reconnecting: true) == "Assioma DUO lost, reconnecting…")
    #expect(InterruptionPolicy.panelText(reason: .deviceLost, deviceName: "Assioma DUO", reconnecting: false) == "Assioma DUO lost")
    #expect(InterruptionPolicy.panelText(reason: .schedulingGap, deviceName: nil, reconnecting: false) == "Mac was asleep")
    #expect(InterruptionPolicy.panelText(reason: .staleData, deviceName: "Assioma DUO", reconnecting: false) == "No power from Assioma DUO")
    #expect(InterruptionPolicy.panelText(reason: .staleData, deviceName: nil, reconnecting: false) == "No power from the selected source")
}

@Test func anInterruptionPauseResumesAfterTwoPedalledSecondsButARidersOwnPauseNever() {
    var interrupted = AutoPause()
    // The engine paused for a lost device; the helper never saw a stop in pedalling.
    #expect(interrupted.update(time: 0, phase: .paused, power: 150, cadence: 90, canResume: true, pausedByInterruption: true) == nil)
    #expect(interrupted.update(time: 1, phase: .paused, power: 150, cadence: 90, canResume: true, pausedByInterruption: true) == nil)
    #expect(interrupted.update(time: 2, phase: .paused, power: 150, cadence: 90, canResume: false, pausedByInterruption: true) == nil) // a device is still away
    #expect(interrupted.update(time: 3, phase: .paused, power: 150, cadence: 90, canResume: true, pausedByInterruption: true) == nil)
    #expect(interrupted.update(time: 5, phase: .paused, power: 150, cadence: 90, canResume: true, pausedByInterruption: true) == .resume)
    var manual = AutoPause()
    for t in 0...10 { #expect(manual.update(time: Double(t), phase: .paused, power: 150, cadence: 90, canResume: true) == nil) }
}
