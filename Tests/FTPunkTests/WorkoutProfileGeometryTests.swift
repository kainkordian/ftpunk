import CoreGraphics
import Testing
@testable import FTPunkDomain

private func geometryPlan() throws -> TrainingPlan {
    try TrainingPlan(kind: .workout, name: "Geometry", ftpWatts: 200, steps: [
        .init("Warm-up", seconds: 300, watts: 100, endWatts: 140), .init("Hard", seconds: 300, watts: 220),
        .init("Easy", seconds: 120, watts: 100), .init("Hard", seconds: 300, watts: 220), .init("Cool", seconds: 180, watts: 90)])
}

@Test func everyBarNamesItsStepAndOutlinesCoverExactlyTheCurrentStepsBars() throws {
    let plan = try geometryPlan(), bars = WorkoutProfile.bars(for: plan)
    #expect(bars.map(\.step) == Array(plan.steps.indices))
    for size in [CGSize(width: 1200, height: 52), CGSize(width: 340, height: 73), CGSize(width: 900, height: 36)] {
        for dashboard in [true, false] {
            let frames = WorkoutProfileGeometry.frames(bars: bars, size: size, left: dashboard ? 0 : 36, dashboard: dashboard)
            #expect(frames.count == bars.count)
            for step in plan.steps.indices {
                let outlines = WorkoutProfileGeometry.outlines(forStep: step, in: frames)
                #expect(outlines.count == 1)
                let own = frames.filter { $0.step == step }.map(\.fill)
                let slot = own.dropFirst().reduce(own[0]) { $0.union($1) }
                for outline in outlines {
                    // Inside the fill's slot, inside the canvas, and a full half line away from both edges.
                    #expect(slot.contains(outline))
                    #expect(CGRect(origin: .zero, size: size).contains(outline))
                    #expect(abs(outline.minX - (slot.minX + WorkoutProfileGeometry.outlineLineWidth / 2)) < 1e-9)
                    #expect(abs(outline.maxY - (size.height - WorkoutProfileGeometry.outlineLineWidth / 2)) < 1e-9)
                    // Never over a neighbouring step's bars.
                    for other in frames where other.step != step { #expect(!outline.intersects(other.fill)) }
                }
            }
        }
    }
}

@Test func theOutlineIsInsetByHalfTheLineAndItsCornersFollowTheFill() throws {
    let bars = WorkoutProfile.bars(for: try geometryPlan())
    let frames = WorkoutProfileGeometry.frames(bars: bars, size: CGSize(width: 1200, height: 52), dashboard: true)
    let first = frames[1]
    #expect(first.fillCornerRadius == 8)
    #expect(first.outlineCornerRadius == 7)
    #expect(abs(first.fill.width - (bars[1].end * 1200 - bars[1].start * 1200 - 4)) < 1e-9)
    #expect(first.outline == first.fill.insetBy(dx: 1, dy: 1))
    #expect(frames[0].sloped && !frames[1].sloped)
    let plain = WorkoutProfileGeometry.frames(bars: bars, size: CGSize(width: 1200, height: 52), dashboard: false)
    #expect(plain[1].fillCornerRadius == 0 && plain[1].outlineCornerRadius == 0)
}

@Test func aStepDrawnAsSeveralBarsIsOneOutlineAndNeverTouchesTheNextStep() {
    func bar(_ step: Int, _ start: Double, _ end: Double) -> ProfileBar {
        ProfileBar(step: step, start: start, end: end, startHeight: 0.5, endHeight: 0.6, zone: nil)
    }
    // Step 1 is a ramp drawn as three bars; steps 0 and 2 are single bars.
    let bars = [bar(0, 0, 0.2), bar(1, 0.2, 0.3), bar(1, 0.3, 0.4), bar(1, 0.4, 0.5), bar(2, 0.5, 1)]
    let frames = WorkoutProfileGeometry.frames(bars: bars, size: CGSize(width: 1000, height: 52), dashboard: true)
    let ramp = WorkoutProfileGeometry.outlines(forStep: 1, in: frames)
    #expect(ramp.count == 1)
    #expect(ramp[0].minX > frames[0].fill.maxX - 0.001 && ramp[0].maxX < frames[4].fill.minX)
    #expect(ramp[0].minX >= frames[1].fill.minX && ramp[0].maxX <= frames[3].fill.maxX)
    #expect(WorkoutProfileGeometry.outlines(forStep: 0, in: frames).count == 1)
    #expect(WorkoutProfileGeometry.outlines(forStep: 7, in: frames).isEmpty)
    // The same step on non-adjacent bars stays two shapes.
    let split = WorkoutProfileGeometry.frames(bars: [bar(0, 0, 0.3), bar(1, 0.3, 0.6), bar(0, 0.6, 1)], size: CGSize(width: 500, height: 52), dashboard: false)
    #expect(WorkoutProfileGeometry.outlines(forStep: 0, in: split).count == 2)
}

@Test func degenerateCanvasesProduceNoFrames() throws {
    let bars = WorkoutProfile.bars(for: try geometryPlan())
    #expect(WorkoutProfileGeometry.frames(bars: bars, size: .zero, dashboard: true).isEmpty)
}
