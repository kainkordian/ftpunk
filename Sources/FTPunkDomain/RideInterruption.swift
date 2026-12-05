import Foundation

/// Why a workout or free ride is paused. The rider's own pause and the automatic stop-pedalling pause are the old
/// ones; the other four are interruptions that used to end the ride and now wait for the rider instead.
public enum PauseReason: String, Codable, Sendable, Equatable, CaseIterable {
    case manual, automatic, deviceLost, staleData, schedulingGap, trainerError

    /// Everything except the rider's own pause resumes by itself once fresh pedalling arrives (when auto-pause is on).
    public var resumesAutomatically: Bool { self != .manual }
    /// The rider has to look at this pause: something other than they or the auto-pause caused it.
    public var isInterruption: Bool { self != .manual && self != .automatic }

    /// A short phrase for the log line and the paused panel when no device name or detail is known.
    public var title: String {
        switch self {
        case .manual: "Paused"
        case .automatic: "Paused, no pedalling"
        case .deviceLost: "A device was lost"
        case .staleData: "No power from the selected source"
        case .schedulingGap: "The app was suspended, for example while the Mac slept"
        case .trainerError: "The trainer reported a problem"
        }
    }

    /// The second event line written with the standard pause event; nil for the two plain pauses.
    public func eventText(detail: String?) -> String? {
        guard isInterruption else { return nil }
        let detail = detail?.trimmingCharacters(in: .whitespacesAndNewlines)
        return "Paused: \(detail.flatMap { $0.isEmpty ? nil : $0 } ?? title)"
    }
}

/// What a device that dropped (or a trainer that failed) does to the ride that is running.
public enum InterruptionAction: Equatable, Sendable {
    /// End the ride as interrupted (the FTP test, which must stay valid or stop).
    case interrupt
    /// Pause the ride and wait for the rider.
    case pause(PauseReason)
    /// Only note it: the ride is already paused, the reconnect banner and the event say the rest.
    case logOnly
    /// The ride is not running.
    case ignore
}

public enum InterruptionPolicy {
    /// A lost device or trainer fault (`reason` is `.deviceLost` or `.trainerError`).
    /// Workouts and free rides (a session with a training plan) pause and wait; the FTP test ends exactly as before.
    public static func action(for reason: PauseReason, hasTrainingPlan: Bool, phase: WorkoutPhase) -> InterruptionAction {
        guard phase.isActive else { return .ignore }
        guard hasTrainingPlan else { return .interrupt }
        switch phase {
        case .waiting, .riding: return .pause(reason)
        case .paused: return .logOnly
        default: return .interrupt
        }
    }

    /// The paused panel's headline. `deviceName` is the device that dropped, `reconnecting` says it is being retried.
    public static func panelText(reason: PauseReason, deviceName: String?, reconnecting: Bool) -> String {
        switch reason {
        case .manual: return "Paused"
        case .automatic: return "Paused · pedal to resume"
        case .deviceLost:
            guard let deviceName else { return "A device was lost" }
            return reconnecting ? "\(deviceName) lost, reconnecting…" : "\(deviceName) lost"
        case .staleData:
            return deviceName.map { "No power from \($0)" } ?? "No power from the selected source"
        case .schedulingGap: return "Mac was asleep"
        case .trainerError: return deviceName.map { "\($0) reported a problem" } ?? "The trainer reported a problem"
        }
    }
}

/// The time-0 event of a recording that starts at the first crank turn.
public enum RideStartEvent {
    public static func text(waited seconds: Double) -> String {
        "Started at first crank turn after \(max(1, Int(seconds.rounded()))) s waiting"
    }
}
