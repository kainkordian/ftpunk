import Foundation

/// Where a device stands for the rider: working, being searched for again after it dropped, or not connected.
public enum DeviceLinkState: String, Equatable, Sendable {
    case connected, reconnecting, disconnected
}

/// The words a recording uses for a device that dropped and came back, so it always says which device it was.
public enum DeviceEventText {
    public static func lost(name: String, reason: String) -> String { "\(name) lost: \(reason)" }
    public static func reconnected(name: String, afterSeconds seconds: Double) -> String {
        "\(name) reconnected after \(max(0, Int(seconds.rounded()))) s"
    }
}

/// The state rules for the devices a ride depends on, with no Bluetooth in them: which drops are retried, what the
/// rider sees while a device is away, and how long it was gone. `BluetoothDevices` feeds it what CoreBluetooth reports.
public struct DeviceLinks: Equatable, Sendable {
    public enum Outcome: Equatable, Sendable {
        /// Keep the peripheral and ask CoreBluetooth to connect to it again.
        case reconnect
        /// Report it as a failure, as before.
        case failure
    }

    public private(set) var states: [DeviceRole: DeviceLinkState] = [:]
    private var lostAt: [DeviceRole: Double] = [:]
    private var names: [DeviceRole: String] = [:]
    public init() {}

    /// Every device that dropped by itself is searched for again: trainer, power meter and heart-rate strap. Only the
    /// trainer and power meter pause a ride while they are away (that is the app's call, not this type's).
    public static func reconnects(_ role: DeviceRole) -> Bool { true }

    public func state(_ role: DeviceRole) -> DeviceLinkState { states[role] ?? .disconnected }
    /// The device that is away, for "Reconnecting Assioma…".
    public func reconnectingName(_ role: DeviceRole) -> String? { state(role) == .reconnecting ? names[role] : nil }
    public var reconnectingRoles: [DeviceRole] { DeviceRole.allCases.filter { state($0) == .reconnecting } }

    /// The device answered. Returns how many seconds it was away when this ends a reconnect.
    @discardableResult public mutating func connected(_ role: DeviceRole, name: String, at time: Double) -> Double? {
        let away = state(role) == .reconnecting ? lostAt[role].map { max(0, time - $0) } : nil
        states[role] = .connected; names[role] = name; lostAt[role] = nil
        return away
    }

    /// A connected device dropped without the rider asking (`riderDisconnected` is the rider asking).
    /// A connected device is retried; a drop of a device that was never connected is a failure.
    public mutating func dropped(_ role: DeviceRole, name: String?, at time: Double) -> Outcome {
        switch state(role) {
        case .connected where Self.reconnects(role):
            states[role] = .reconnecting; lostAt[role] = time; names[role] = name ?? names[role] ?? role.title
            return .reconnect
        case .reconnecting:
            return .reconnect
        default:
            states[role] = .disconnected; lostAt[role] = nil
            return .failure
        }
    }

    /// A connection attempt ended without a connection. While reconnecting that only means "try again".
    public mutating func attemptFailed(_ role: DeviceRole) -> Outcome {
        if state(role) == .reconnecting { return .reconnect }
        states[role] = .disconnected; lostAt[role] = nil
        return .failure
    }

    /// The rider disconnected the device (or picked another one): no retry, nothing to wait for.
    public mutating func riderDisconnected(_ role: DeviceRole) {
        states[role] = .disconnected; lostAt[role] = nil; names[role] = nil
    }

    /// Bluetooth went off. Devices that were connected stay "reconnecting" and are connected again when it comes back;
    /// the roles that just started waiting are returned so the drop can be reported once.
    public mutating func bluetoothUnavailable(at time: Double, names current: [DeviceRole: String]) -> [DeviceRole] {
        var newlyLost: [DeviceRole] = []
        for role in DeviceRole.allCases where state(role) == .connected {
            if Self.reconnects(role) {
                states[role] = .reconnecting; lostAt[role] = time; names[role] = current[role] ?? names[role] ?? role.title
                newlyLost.append(role)
            } else { states[role] = .disconnected }
        }
        return newlyLost
    }
}
