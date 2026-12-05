import Foundation

/// One rider-facing choice that maps onto `AppModel.powerSource` + `powerMatchingEnabled`.
public enum PowerMode: String, CaseIterable, Identifiable, Sendable {
    case trainer, meterMatched, meterRecordOnly
    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .trainer: "Trainer"
        case .meterMatched: "Power meter — trainer follows the meter"
        case .meterRecordOnly: "Power meter — record only, no matching"
        }
    }

    /// The mode a stored (source, matching) pair represents. Without a connected meter the answer is always `.trainer`.
    public static func resolve(powerSource: PowerSource, matchingEnabled: Bool, meterConnected: Bool) -> PowerMode {
        guard meterConnected, powerSource == .externalPowerMeter else { return .trainer }
        return matchingEnabled ? .meterMatched : .meterRecordOnly
    }

    /// The model values for this mode. `.trainer` keeps the stored matching preference for the next time a meter is used.
    public func settings(currentMatching: Bool) -> (powerSource: PowerSource, matchingEnabled: Bool) {
        switch self {
        case .trainer: (.trainer, currentMatching)
        case .meterMatched: (.externalPowerMeter, true)
        case .meterRecordOnly: (.externalPowerMeter, false)
        }
    }
}

/// What the app does when an external power meter becomes ready (its power characteristic starts notifying, which also
/// happens on every reconnect).
public enum MeterReadyAction: Equatable, Sendable {
    /// Nothing: a ride or a start is under way, and the source never changes then.
    case nothing
    /// No mode has ever been chosen: ask once.
    case ask
    /// A mode was chosen before: apply it without asking.
    case apply(PowerMode)
}

/// The rider's remembered `PowerMode`, kept in UserDefaults whenever it is chosen.
public enum PowerModeMemory {
    public static let key = "powerMode"
    /// The key of the earlier matching-only choice.
    public static let legacyMatchingKey = "powerMatchingEnabled"

    /// The remembered mode at launch. A stored mode wins. Without one, an existing `powerMatchingEnabled` value means
    /// the rider has chosen before: it becomes the matching mode, so the dialog does not come back. Otherwise nil.
    public static func initial(storedRawValue: String?, legacyMatchingEnabled: Bool?) -> PowerMode? {
        if let storedRawValue, let mode = PowerMode(rawValue: storedRawValue) { return mode }
        return legacyMatchingEnabled.map { $0 ? .meterMatched : .meterRecordOnly }
    }

    /// The mode a choice of "use power matching" (or not) in the dialog represents.
    public static func mode(forMatching enabled: Bool) -> PowerMode { enabled ? .meterMatched : .meterRecordOnly }

    public static func onMeterReady(remembered: PowerMode?, busy: Bool) -> MeterReadyAction {
        if busy { return .nothing }
        return remembered.map(MeterReadyAction.apply) ?? .ask
    }
}
