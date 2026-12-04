import Testing
import FTPunkDomain
import FTPunkStorage
@testable import FTPunkApp

@Test @MainActor func readingARideForThePixelRideNeverChangesIt() async throws {
    let model = try AppModel(store: LocalStore(inMemory: true), preview: true)
    await model.start(); model.mockPaused = true
    model.skipMockWarmup(); model.advanceMock(seconds: 40)
    let before = try #require(model.engine)
    var motion = RideVisualMotion()
    for _ in 0..<120 {
        let state = RideVisualState.make(RideVisualInput(model: model, engine: try #require(model.engine)))
        motion.advance(by: 0.1, state: state)
        _ = RideVisualRaster.image(RideVisualScene(state: state, motion: motion))
    }
    let after = try #require(model.engine)
    #expect(after.targetPower == before.targetPower && after.phase == before.phase && after.session.samples.count == before.session.samples.count)
    model.stop()
}
