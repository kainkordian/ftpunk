import Foundation
import Testing
import FTPunkDomain
import FTPunkStorage
@testable import FTPunkApp

private func standingInput(mode: RideVisualMode = .workout, phase: WorkoutPhase = .riding, power: Double?, sprint: Double?, peak: Double? = nil,
                           weight: Double? = 75, ftp: Double? = 250, cadence: Double? = 100) -> RideVisualInput {
    .init(mode: mode, phase: phase, power: power, cadence: cadence, ftp: ftp,
          ramp: mode == .ftpTest ? .init(phaseSeconds: 120, warmupSeconds: 60, cooldownSeconds: 180, stepSeconds: 12, rampSeconds: 120) : nil,
          step: mode == .workout ? .init(index: 1, count: 3, startWatts: 300, endWatts: 300, seconds: 60, remaining: 30) : nil,
          weightKG: weight, sprintPower: sprint, sprintPeak: peak ?? sprint)
}
private func stands(_ input: RideVisualInput) -> Bool { RideVisualState.make(input).posture == .standing }

@Test @MainActor func theOnOffSwitchKeepsTheChosenPlacement() throws {
    let model = try AppModel(store: LocalStore(inMemory: true), preview: true)
    model.rideVisualPlacement = .hero
    #expect(model.rideVisualEnabled)
    model.rideVisualEnabled = true
    #expect(model.rideVisualPlacement == .hero)
    model.rideVisualEnabled = false
    #expect(model.rideVisualPlacement == .off)
    model.rideVisualEnabled = true
    #expect(model.rideVisualPlacement == .strip)
}
