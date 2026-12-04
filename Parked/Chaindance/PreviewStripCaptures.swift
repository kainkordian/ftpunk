import SwiftUI
import AppKit
import FTPunkDomain

@MainActor enum ParkedStripCaptures {
    /// Chaindance on its own, at a few efforts, so the artwork can be reviewed without a whole screen.
    private static func captureStrips(to directory: URL) throws {
        let ramp = RideVisualInput.Ramp(phaseSeconds: 360, warmupSeconds: 60, cooldownSeconds: 180, stepSeconds: 12, rampSeconds: 360, bestMinuteWatts: 290)
        func step(_ index: Int, watts: Double, remaining: Double, next: Double? = nil) -> RideVisualInput.Step {
            .init(index: index, count: 11, startWatts: watts, endWatts: watts, seconds: 180, remaining: remaining,
                  next: next.map { .init(seconds: 180, startWatts: $0, endWatts: $0) })
        }
        let inputs: [(String, RideVisualInput)] = [
            ("recovery", .init(mode: .workout, phase: .riding, power: 110, cadence: 85, ftp: 250, step: step(2, watts: 125, remaining: 90))),
            ("endurance", .init(mode: .workout, phase: .riding, power: 165, cadence: 88, ftp: 250, step: step(0, watts: 165, remaining: 90))),
            ("tempo", .init(mode: .ftpTest, phase: .ramp, power: 205, cadence: 90, ftp: 250, ramp: ramp)),
            ("sweet-spot", .init(mode: .ftpTest, phase: .ramp, power: 225, cadence: 90, ftp: 250, ramp: ramp)),
            ("threshold", .init(mode: .ftpTest, phase: .ramp, power: 250, cadence: 92, ftp: 250, ramp: ramp)),
            ("vo2max", .init(mode: .workout, phase: .riding, power: 288, cadence: 95, ftp: 250, step: step(3, watts: 288, remaining: 8, next: 125))),
            ("paused", .init(mode: .workout, phase: .paused, ftp: 250, step: step(3, watts: 288, remaining: 90))),
            ("summit", .init(mode: .ftpTest, phase: .cooldown, power: 120, cadence: 70, ftp: 250,
                             ramp: .init(phaseSeconds: 1, warmupSeconds: 60, cooldownSeconds: 180, stepSeconds: 12, rampSeconds: 560, bestMinuteWatts: 290)))
        ]
        for (name, input) in inputs {
            var motion = RideVisualMotion()
            let state = RideVisualState.make(input)
            for _ in 0..<60 { motion.advance(by: 0.1, state: state) }
            let view = NSHostingView(rootView: RideVisualImage(scene: RideVisualScene(state: state, motion: motion, spriteRider: true))
                .padding().frame(width: 393, height: 160).background(Color.black).preferredColorScheme(.dark))
            view.appearance = NSAppearance(named: .darkAqua)
            view.frame = NSRect(x: 0, y: 0, width: 393, height: 160)
            view.layoutSubtreeIfNeeded()
            guard let bitmap = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { continue }
            view.cacheDisplay(in: view.bounds, to: bitmap)
            if let data = bitmap.representation(using: .png, properties: [:]) {
                try data.write(to: directory.appendingPathComponent("ride-visual-\(name).png"), options: .atomic)
            }
        }
    }
}
