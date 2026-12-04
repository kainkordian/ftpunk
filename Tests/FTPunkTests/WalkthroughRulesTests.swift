import Foundation
import Testing
import FTPunkDomain
import FTPunkStorage
@testable import FTPunkApp

@Test func recentCalendarWindowExcludesTodayUndatedAndOtherRiders() throws {
    let rider = UUID(), other = UUID()
    let plan = try TrainingPlan(kind: .workout, name: "Tempo", steps: [.init("Ride", seconds: 600, watts: 150)])
    let workouts = ["2026-11-08", "2026-11-09", "2026-11-15", "2026-11-16", "2026-11-17", nil].enumerated().map {
        CachedWorkout(id: "intervals:\($0.offset)", riderID: rider, source: "Intervals.icu", plan: plan, scheduledDate: $0.element)
    } + [CachedWorkout(id: "intervals:other", riderID: other, source: "Intervals.icu", plan: plan, scheduledDate: "2026-11-15")]
    #expect(TodayWorkouts.recent(workouts.reversed(), riderID: rider, today: "2026-11-16").map(\.scheduledDate) == ["2026-11-09", "2026-11-15"])
    #expect(TodayWorkouts.recent(workouts, riderID: rider, today: "invalid").isEmpty)
    #expect(TodayWorkouts.select(workouts, riderID: rider, today: "2026-11-16", connected: true) == .today(["intervals:3"]))
    #expect(TodayWorkouts.upcoming(workouts, riderID: rider, today: "2026-11-16").map(\.id) == ["intervals:4", "intervals:5"])
}

@Test func calendarCompletionMatchesLocalDayRiderAndNameAndRequiresSavedRealRide() throws {
    var calendar = Calendar(identifier: .gregorian); calendar.timeZone = TimeZone(secondsFromGMT: 7200)!
    let rider = UUID()
    let plan = try TrainingPlan(kind: .workout, name: "Tempo", steps: [.init("Ride", seconds: 600, watts: 150)])
    let workout = CachedWorkout(id: "intervals:1", riderID: rider, source: "Intervals.icu", plan: plan, scheduledDate: "2026-11-15")
    var ride = TestSession(startedAt: try #require(ScheduledDate.date(from: "2026-11-15", calendar: calendar)), configuration: try SessionConfiguration(riderID: rider))
    ride.training = plan; ride.endedAtOffset = 600; ride.outcome = .completed
    #expect(TodayWorkouts.wasRidden(workout, sessions: [ride], calendar: calendar))
    var wrong = ride; wrong.startedAt = ride.startedAt.addingTimeInterval(-1)
    #expect(!TodayWorkouts.wasRidden(workout, sessions: [wrong], calendar: calendar))
    wrong = ride; wrong.configuration = try SessionConfiguration(riderID: UUID())
    #expect(!TodayWorkouts.wasRidden(workout, sessions: [wrong], calendar: calendar))
    wrong = ride; wrong.isDemo = true
    #expect(!TodayWorkouts.wasRidden(workout, sessions: [wrong], calendar: calendar))
    wrong = ride; wrong.endedAtOffset = nil
    #expect(!TodayWorkouts.wasRidden(workout, sessions: [wrong], calendar: calendar))
    wrong = ride; wrong.training = try TrainingPlan(kind: .workout, name: "Other", steps: plan.steps)
    #expect(!TodayWorkouts.wasRidden(workout, sessions: [wrong], calendar: calendar))
}

@Test @MainActor func reviewPreviewsIncludePastCalendarAndEveryActivityBadge() async throws {
    let model = try AppModel(store: LocalStore(inMemory: true), preview: true)
    try await PreviewScenarios.apply(.appHome, to: model)
    let recent = TodayWorkouts.recent(model.workoutLibrary, riderID: model.profile.id, today: ScheduledDate.string(for: Date()))
    #expect(recent.count == 3 && recent.filter { TodayWorkouts.wasRidden($0, sessions: model.history) }.count == 1)
    try await PreviewScenarios.apply(.appProgress, to: model)
    let badges = Set(model.history.flatMap { session in ActivityRowModel.make(session, uploadStatus: model.jobs.first { $0.sessionID == session.id }?.status).badges })
    #expect(badges.isSuperset(of: [.uploaded, .uploadQueued, .uploadFailed, .interrupted]))
}

@Test func workoutBarStateAndCountUseFlattenedStepsIncludingRampsAndRepeats() throws {
    let plan = try TrainingPlan(kind: .workout, name: "Ramps and repeats", steps: [
        .init("Ramp", seconds: 60, watts: 100, endWatts: 200), .init("Work", seconds: 60, watts: 220),
        .init("Rest", seconds: 60, watts: 120), .init("Work", seconds: 60, watts: 220), .init("Rest", seconds: 60, watts: 120)])
    #expect((0..<5).map { WorkoutStepState.make(index: $0, currentStep: 1, count: 5) } == [.finished, .current, .upcoming, .upcoming, .upcoming])
    #expect(WorkoutStepState.make(index: 0, currentStep: 0, count: 5) == .current)
    #expect(WorkoutStepState.make(index: 0, currentStep: nil, count: 5) == nil)
    #expect(WorkoutStepState.make(index: 5, currentStep: 0, count: 5) == nil)
    #expect(WorkoutStepState.make(index: 0, currentStep: 5, count: 5) == nil)
    #expect(WorkoutStepCount.make(plan: plan, index: 3)?.text == "4/5")
    #expect(WorkoutStepCount.make(plan: plan, index: 3)?.spokenText == "Step 4 of 5")
    #expect(WorkoutStepCount.make(plan: plan, index: nil) == nil)
    #expect(WorkoutStepCount.make(plan: plan, index: -1) == nil)
    #expect(WorkoutStepCount.make(plan: plan, index: 5) == nil)
    #expect(WorkoutStepCount.make(plan: nil, index: 0) == nil)
    #expect(WorkoutStepCount.make(plan: try .freeRide(watts: 100), index: 0) == nil)
}

@Test @MainActor func workoutPreflightPreviewHasSevenStepsAndScalesValuesLive() async throws {
    let model = try AppModel(store: LocalStore(inMemory: true), preview: true)
    try await PreviewScenarios.apply(.preflightWorkout, to: model)
    #expect(model.libraryFTP == 245 && model.preflightIntensity == 100 && !model.cockpitPresented)
    guard case .workout(let ref) = model.preflightPath.first else { Issue.record("Expected workout pre-flight"); return }
    let detail = try #require(model.workoutDetail(for: ref)), plan = try #require(detail.plan)
    #expect(plan.steps.count == 7 && plan.ftpWatts == 245)
    model.preflightIntensity = 110
    let steps = WorkoutPreview.steps(for: plan, intensity: model.preflightIntensity)
    #expect(steps.first?.wattsText == "162 W" && steps.first?.percentText == "66 %")
    #expect(WorkoutPreview.steps(for: plan, showValues: false).allSatisfy { $0.percentText == nil })
}

@Test @MainActor func matcherTuningIsRampForFTPAndTrainingForWorkoutAndFreeERG() async throws {
    let model = try AppModel(store: LocalStore(inMemory: true), preview: true)
    await model.start()
    #expect(model.powerMatcher.tuning == .ramp)
    model.stop(); model.closeCockpit()
    let plan = try TrainingPlan(kind: .workout, name: "Test", steps: [.init("Ride", seconds: 60, watts: 150)])
    await model.start(training: plan)
    #expect(model.powerMatcher.tuning == .training)
    model.stop(); model.closeCockpit()
    await model.start(training: try .freeRide(watts: 150))
    #expect(model.powerMatcher.tuning == .training)
    model.stop()
}
