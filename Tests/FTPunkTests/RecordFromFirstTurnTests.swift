import Foundation
import Testing
import FTPunkDomain
import FTPunkStorage
@testable import FTPunkApp

// Plan 14, step 3: the recording starts at the first crank turn.

/// The preview fixture's ramp (warm-up, ramp to exhaustion, cooldown) with `waiting` seconds of not pedalling in front.
/// After the first crank turn the caller measures time from there (`timeOffset`), as the app does.
@MainActor private func replayedRamp(waiting: Double) throws -> RampEngine {
    let rider = PreviewFixtures.rider()
    let configuration = try SessionConfiguration(preset: .standard, priorFTP: rider.currentFTP, weightKG: rider.weightKG,
                                                 warmupSeconds: 10, cooldownSeconds: 10, riderID: rider.id, riderName: rider.name)
    var engine = RampEngine(configuration: configuration, date: Date(timeIntervalSince1970: 1_793_700_000))
    var stream = MockRideStream()
    var seconds = 0.5
    while seconds < waiting { // resting on the bike: no cadence, no power
        engine.receive(RideSample(time: seconds, power: 0, cadence: 0)); engine.tick(at: seconds); seconds += 0.5
    }
    for index in 1...3600 where engine.phase.isActive {
        let now = waiting + Double(index) / 2 - engine.timeOffset
        let target = engine.targetPower ?? configuration.warmupPower
        var sample = stream.sample(at: Double(index) / 2, target: target, phase: engine.phase, manualPower: Double(target))
        sample.time = now
        engine.receive(sample); engine.tick(at: now)
    }
    return engine
}

@Test @MainActor func theRampResultIsIdenticalWithNoWaitingAndWithThirtySecondsOfWaiting() throws {
    let direct = try replayedRamp(waiting: 0), waited = try replayedRamp(waiting: 30)
    #expect(direct.phase == .completed && waited.phase == .completed)
    let a = direct.session, b = waited.session
    #expect(a.result != nil && a.result == b.result)
    #expect(a.result?.estimatedFTP == b.result?.estimatedFTP && a.result?.bestMinutePower == b.result?.bestMinutePower)
    #expect(a.outcome == b.outcome && a.outcome != nil)
    #expect(a.rampStart == b.rampStart && a.rampEnd == b.rampEnd && a.cooldownStart == b.cooldownStart && a.endedAtOffset == b.endedAtOffset)
    #expect(a.rampEnd.flatMap { end in a.rampStart.map { end - $0 } } == b.rampEnd.flatMap { end in b.rampStart.map { end - $0 } })
    #expect(a.samples == b.samples)
    #expect(a.samples.first?.time == 0)
    // Only the time-0 note differs: it says how long the rider waited.
    #expect(Array(a.events.dropFirst()) == Array(b.events.dropFirst()))
    #expect(a.events.first?.time == 0 && b.events.first?.time == 0)
    #expect(b.events.first?.message == "Started at first crank turn after 31 s waiting")
    #expect(b.events.filter { $0.message.hasPrefix("Started at first crank turn") }.count == 1)
    // The recording's start time moved forward by the waiting.
    #expect(abs(b.startedAt.timeIntervalSince(a.startedAt) - 30) < 1e-6)
    #expect(waited.hasStarted && !waited.recordedNothing)
}

@Test func waitingReadingsAreShownButNeverRecorded() throws {
    var e = RideEngine(configuration: try SessionConfiguration(warmupSeconds: 0, powerSource: .trainer, cadenceSource: .trainer))
    for t in 1...20 { e.receive(RideSample(time: Double(t), power: 0, cadence: 0)); e.tick(at: Double(t)) }
    #expect(e.phase == .waiting && e.session.samples.isEmpty && e.recordedNothing)
    #expect(e.liveSession.samples.count == 20) // the waiting screen can still show live power and cadence
    #expect(e.takeRebase() == nil)
    e.receive(RideSample(time: 21, power: 150, cadence: 80)); e.tick(at: 21)
    #expect(e.phase == .ramp && e.hasStarted)
    #expect(e.session.samples.map(\.time) == [0] && e.session.samples.first?.power == 150)
    #expect(e.takeRebase() == 21 && e.takeRebase() == nil)
    #expect(e.timeOffset == 21 && e.phaseStartedAt == 0 && e.session.rampStart == 0)
    #expect(e.session.events.map(\.message) == ["Started at first crank turn after 21 s waiting", "Ramp test"])
    #expect(e.session.events.allSatisfy { $0.time == 0 })
    #expect(e.liveSession.samples == e.session.samples)
}

@Test func aRideThatStartsAtTimeZeroGetsNoWaitingNote() throws {
    var e = RideEngine(configuration: try SessionConfiguration(warmupSeconds: 0, powerSource: .trainer, cadenceSource: .trainer))
    e.receive(RideSample(time: 0, power: 150, cadence: 80)); e.tick(at: 0)
    #expect(e.takeRebase() == nil && e.timeOffset == 0)
    #expect(e.session.events.map(\.message) == ["Ramp test"] && e.session.samples.count == 1)
}

@Test @MainActor func endingWhileStillWaitingSavesNothing() async throws {
    let store = try LocalStore(inMemory: true), model = try AppModel(store: store, preview: true)
    await model.start(training: try .freeRide(watts: 120))
    model.mockPaused = true // nobody has pedalled yet
    #expect(model.engine?.phase == .waiting)
    model.stop()
    #expect(!model.isActive && model.engine?.recordedNothing == true)
    let saved = try store.sessions()
    #expect(model.history.isEmpty && saved.isEmpty)
    #expect(model.uploadConsent == nil)
}

@Test @MainActor func aDemoRideThatStartsPedallingIsRecordedFromThatMoment() async throws {
    let store = try LocalStore(inMemory: true), model = try AppModel(store: store, preview: true)
    await model.start(training: try .freeRide(watts: 120))
    model.advanceMock(seconds: 5); model.mockPaused = true
    let session = try #require(model.engine?.session)
    #expect(model.engine?.hasStarted == true && session.samples.first?.time == 0)
    model.stop()
    #expect(model.history.count == 1)
}

@Test @MainActor func aDeviceRowSaysReconnectingWhileTheLinkIsBeingRestored() {
    #expect(DeviceStatusRow.subtitle(role: .pedals, connectedName: nil, detail: nil, reconnectingName: "Assioma") == "Reconnecting Assioma…")
    #expect(DeviceStatusRow.subtitle(role: .pedals, connectedName: "Assioma", detail: nil, reconnectingName: nil) == "Assioma")
}
