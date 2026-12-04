import Foundation
import Testing
import FTPunkDomain
import FTPunkStorage
@testable import FTPunkApp

private func ramp(_ seconds: Double, phase: Double? = nil, best: Double? = 290, warmup: Double = 60, cooldown: Double = 180) -> RideVisualInput.Ramp {
    .init(phaseSeconds: phase ?? seconds, warmupSeconds: warmup, cooldownSeconds: cooldown, stepSeconds: 12, rampSeconds: seconds, bestMinuteWatts: best)
}
private func rampState(power: Double?, cadence: Double? = 90, ftp: Double? = 250, seconds: Double = 168, phase: WorkoutPhase = .ramp, speed: Double = 1) -> RideVisualState {
    .make(.init(mode: .ftpTest, phase: phase, power: power, cadence: cadence, ftp: ftp, playbackSpeed: speed, ramp: ramp(seconds)))
}
private func workoutState(power: Double? = 250, step: RideVisualInput.Step, phase: WorkoutPhase = .riding, ftp: Double? = 250, cadence: Double? = 90) -> RideVisualState {
    .make(.init(mode: .workout, phase: phase, power: power, cadence: cadence, ftp: ftp, step: step))
}
private func step(index: Int = 2, count: Int = 9, watts: Double = 225, end: Double? = nil, seconds: Double = 300, remaining: Double = 120,
                  next: RideVisualInput.Step.Next? = nil) -> RideVisualInput.Step {
    .init(index: index, count: count, startWatts: watts, endWatts: end ?? watts, seconds: seconds, remaining: remaining, next: next)
}

// MARK: Intensity

@Test func theToggleIsOffByDefaultAndKeepsExplicitChoicesFromTheOldStelvioSwitch() throws {
    #expect(!RideVisualPreference.resolve(stored: nil, legacy: nil))
    #expect(!RideVisualPreference.resolve(stored: nil, legacy: false))
    #expect(RideVisualPreference.resolve(stored: nil, legacy: true))
    #expect(!RideVisualPreference.resolve(stored: false, legacy: true) && RideVisualPreference.resolve(stored: true, legacy: false))

    let suite = "ftpunk.tests.\(UUID().uuidString)"
    let defaults = try #require(UserDefaults(suiteName: suite))
    defer { defaults.removePersistentDomain(forName: suite) }
    #expect(!RideVisualPreference.load(from: defaults) && defaults.object(forKey: RideVisualPreference.key) == nil) // untouched: still the default
    defaults.set(false, forKey: RideVisualPreference.legacyKey)
    #expect(!RideVisualPreference.load(from: defaults))
    #expect(defaults.object(forKey: RideVisualPreference.key) as? Bool == false && defaults.object(forKey: RideVisualPreference.legacyKey) == nil)
    RideVisualPreference.save(true, to: defaults)
    #expect(RideVisualPreference.load(from: defaults)) // the new key wins from then on
    let other = try #require(UserDefaults(suiteName: suite + ".b"))
    defer { other.removePersistentDomain(forName: suite + ".b") }
    other.set(true, forKey: RideVisualPreference.legacyKey)
    #expect(RideVisualPreference.load(from: other) && other.object(forKey: RideVisualPreference.key) as? Bool == true)
}

@Test @MainActor func theCockpitToggleIsPartOfTheModelAndPreviewsStartWithItOn() throws {
    let model = try AppModel(store: LocalStore(inMemory: true), preview: true)
    #expect(model.rideVisualEnabled)
    model.rideVisualEnabled = false
    #expect(!model.rideVisualEnabled)
    try model.resetPreview()
    #expect(model.rideVisualEnabled) // a scenario starts from the default
}

// MARK: Motion bookkeeping

@Test func motionAccumulatesDistanceCranksAndAnnouncedSigns() {
    let moving = rampState(power: 250, cadence: 90)
    var motion = RideVisualMotion()
    for _ in 0..<10 { motion.advance(by: 0.1, state: moving) }
    #expect(abs(motion.distance - moving.worldSpeed) < 1e-9 && abs(motion.time - 1) < 1e-9)
    #expect(abs(motion.crankTurns - 1.5) < 1e-9) // 90 rpm for one second
    var paused = motion
    let stopped = workoutState(power: nil, step: step(), phase: .paused, cadence: nil)
    paused.advance(by: 0.2, state: stopped)
    #expect(paused.distance == motion.distance && paused.crankTurns == motion.crankTurns)
    var clamped = RideVisualMotion()
    clamped.advance(by: 100, state: moving); clamped.advance(by: .nan, state: moving); clamped.advance(by: -3, state: moving)
    #expect(abs(clamped.distance - moving.worldSpeed * 0.25) < 1e-9)
    // Debug playback speeds the scenery up and the crank, within what is readable.
    let slow = rampState(power: 100, cadence: 90), fast = rampState(power: 100, cadence: 90, speed: 4)
    var normal = RideVisualMotion(), quick = RideVisualMotion()
    normal.advance(by: 0.1, state: slow); quick.advance(by: 0.1, state: fast)
    #expect(quick.time > 0.39 && abs(quick.distance - normal.distance * 4) < 1e-9)
}

@Test func eachLevelAndStepSignIsAnnouncedOnceAndAlignsWithTheDistrictChange() {
    var motion = RideVisualMotion()
    let level = rampState(power: 250, seconds: 105)
    for _ in 0..<5 { motion.advance(by: 0.1, state: level) }
    #expect(motion.markers.map(\.text) == ["LVL 10"] && motion.markers[0].kind == .level)
    let sign = motion.markers[0]
    #expect(sign.worldX > motion.distance)
    for _ in 0..<5 { motion.advance(by: 0.1, state: level) }
    #expect(motion.markers.count == 1) // not announced again
    // Workout: a billboard, a gantry and a district that starts exactly at the gantry.
    var workout = RideVisualMotion()
    let next = RideVisualInput.Step.Next(seconds: 180, startWatts: 125, endWatts: 125)
    let approaching = workoutState(power: 288, step: step(watts: 288, remaining: 8, next: next))
    workout.advance(by: 0.1, state: approaching)
    #expect(workout.markers.map(\.kind) == [.billboard, .gantry] && workout.markers[0].text == "NEXT 3:00 · 125 W")
    let gantry = workout.markers[1]
    #expect(workout.district(atWorldX: gantry.worldX - 1)?.kind == .market && workout.district(atWorldX: gantry.worldX)?.kind == .residential)
    #expect(workout.markers[0].worldX < gantry.worldX)
    // When the step really changes the district is already there; nothing new is added.
    let after = workoutState(power: 130, step: step(index: 3, watts: 125, seconds: 180, remaining: 170))
    workout.advance(by: 0.1, state: after)
    #expect(workout.segments.count == 2)
    // A change nobody announced starts a district a little way ahead.
    var surprise = RideVisualMotion()
    surprise.advance(by: 0.1, state: workoutState(power: 250, step: step(watts: 250)))
    surprise.advance(by: 0.1, state: workoutState(power: 120, step: step(watts: 120)))
    #expect(surprise.segments.count == 2 && surprise.segments[1].district.kind == .residential && surprise.segments[1].startX > surprise.distance)
}

@Test func freeRideGatesAppearOnTargetChangesButNotAtTheStart() {
    func state(_ target: Int) -> RideVisualState { .make(.init(mode: .freeERG, phase: .riding, power: 140, cadence: 90, ftp: 250, target: target)) }
    var motion = RideVisualMotion()
    motion.advance(by: 0.1, state: state(150)); motion.advance(by: 0.1, state: state(150))
    #expect(motion.markers.isEmpty)
    motion.advance(by: 0.1, state: state(160))
    #expect(motion.markers.map(\.text) == ["160 W"] && motion.markers[0].kind == .gate)
    motion.advance(by: 0.1, state: state(160))
    #expect(motion.markers.count == 1)
}

@Test func markersAndOldDistrictsAreDroppedOnceBehindTheRider() {
    var motion = RideVisualMotion()
    let state = rampState(power: 250, seconds: 105)
    motion.advance(by: 0.1, state: state)
    let first = motion.markers[0]
    let rolling = rampState(power: 500)
    for _ in 0..<200 { motion.advance(by: 0.25, state: rolling) }
    #expect(!motion.markers.contains(first))
    #expect(motion.distance > first.worldX + 90)
}

// MARK: Layout constants

@Test func theStripKeepsAFixedShortAspect() {
    #expect(RideVisualRaster.width == 192 && RideVisualRaster.height == 60)
    #expect(Double(RideVisualRaster.width) / Double(RideVisualRaster.height) == 3.2) // 16:5
}
