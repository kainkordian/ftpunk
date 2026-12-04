import Foundation

public enum WorkoutStepState: Equatable, Sendable {
    case finished, current, upcoming
    public var opacity: Double { switch self { case .finished: 0.4; case .current: 1; case .upcoming: 0.75 } }
    /// Indices refer to the flattened plan, so every repeat and an entire ramp is one step.
    public static func make(index: Int, currentStep: Int?, count: Int) -> Self? {
        guard let currentStep, (0..<count).contains(index), (0..<count).contains(currentStep) else { return nil }
        return index < currentStep ? .finished : index == currentStep ? .current : .upcoming
    }
}
public struct WorkoutStepCount: Equatable, Sendable {
    public let text: String
    public let spokenText: String
    public static func make(plan: TrainingPlan?, index: Int?) -> Self? {
        guard let plan, plan.kind == .workout, let index, plan.steps.indices.contains(index) else { return nil }
        return Self(text: "\(index + 1)/\(plan.steps.count)", spokenText: "Step \(index + 1) of \(plan.steps.count)")
    }
}
