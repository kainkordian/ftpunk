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

@Test func theStandingRiderIsDrawnHigherAtEveryCrankFrame() throws {
    let seated = RideVisualState.make(standingInput(power: 400, sprint: 400, cadence: 95))
    let up = RideVisualState.make(standingInput(power: 560, sprint: 600, cadence: 95))
    #expect(seated.posture == .drops && up.posture == .standing)
    func helmetTop(_ state: RideVisualState, crank: Double) -> Int? {
        let canvas = RideVisualRaster.pixels(RideVisualScene(state: state, motion: RideVisualMotion(distance: 40, time: 0.5, crankTurns: crank), animated: true))
        let helmet = Ink(255, 0, 154)
        for row in 0..<60 { for column in 30..<110 where canvas.ink(column, row) == helmet { return row } }
        return nil
    }
    for crank in [0.0, 0.25, 0.5, 0.75] {
        let high = try #require(helmetTop(up, crank: crank)), low = try #require(helmetTop(seated, crank: crank))
        #expect(high < low, "crank \(crank)")
    }
}

@Test func cockpitLayoutChoosesStripHeroAndSideBySide() {
    let off = CockpitLayout.make(phase: .riding, accessibilitySize: false)
    #expect(off.visual == .off && off.showsCoachingLine && !off.sideBySide)
    let strip = CockpitLayout.make(phase: .riding, accessibilitySize: false, rideVisual: .strip, containerWidth: 1200)
    #expect(strip.visual == .strip && !strip.showsCoachingLine && !strip.sideBySide)
    let hero = CockpitLayout.make(phase: .riding, accessibilitySize: false, rideVisual: .hero, containerWidth: 700)
    #expect(hero.visual == .hero && !hero.sideBySide)
    #expect(CockpitLayout.make(phase: .riding, accessibilitySize: false, rideVisual: .hero, containerWidth: 900).sideBySide)
    #expect(!CockpitLayout.make(phase: .riding, accessibilitySize: false, rideVisual: .hero, containerWidth: 899).sideBySide)
    #expect(!CockpitLayout.make(phase: .riding, accessibilitySize: false, rideVisual: .hero, containerWidth: 1200, regularWidthClass: false).sideBySide)
    // Accessibility sizes: the numbers come first, so the hero becomes the strip.
    let large = CockpitLayout.make(phase: .riding, accessibilitySize: true, rideVisual: .hero, containerWidth: 1200)
    #expect(large.visual == .strip && !large.sideBySide)
}

@Test func placementMigratesFromTheOldToggle() throws {
    #expect(RideVisualPreference.resolvePlacement(stored: nil, enabled: nil, legacy: nil) == .off)
    #expect(RideVisualPreference.resolvePlacement(stored: nil, enabled: true, legacy: nil) == .strip)
    #expect(RideVisualPreference.resolvePlacement(stored: nil, enabled: false, legacy: true) == .off)
    #expect(RideVisualPreference.resolvePlacement(stored: "hero", enabled: false, legacy: nil) == .hero)
    #expect(RideVisualPreference.resolvePlacement(stored: "nonsense", enabled: false, legacy: nil) == .off)
    let suite = "ftpunk.placement.\(UUID().uuidString)"
    let defaults = try #require(UserDefaults(suiteName: suite))
    defer { defaults.removePersistentDomain(forName: suite) }
    #expect(RideVisualPreference.loadPlacement(from: defaults) == .off)
    #expect(RideVisualPreference.resolvePlacement(stored: "strip", enabled: false, legacy: nil) == .strip)
    defaults.set(false, forKey: RideVisualPreference.key) // an older build's "off"
    #expect(RideVisualPreference.loadPlacement(from: defaults) == .off)
    RideVisualPreference.savePlacement(.hero, to: defaults)
    #expect(RideVisualPreference.loadPlacement(from: defaults) == .hero && RideVisualPreference.load(from: defaults))
    #expect(RideVisualPlacement.off.next == .strip && RideVisualPlacement.strip.next == .hero && RideVisualPlacement.hero.next == .off)
    #expect(RideVisualBranding.name == "Chaindance")
}

