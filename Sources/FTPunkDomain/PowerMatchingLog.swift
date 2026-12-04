import Foundation

public struct PowerMatchingSnapshot: Sendable {
    public let gain, offset, warmth, fadeSeconds: Double
    public let measurements: Int
    public init(gain: Double, offset: Double, warmth: Double, fadeSeconds: Double, measurements: Int) {
        self.gain = gain; self.offset = offset; self.warmth = warmth; self.fadeSeconds = fadeSeconds; self.measurements = measurements
    }
}
public enum PowerMatchingLog {
    public static func summary(_ value: PowerMatchingSnapshot, label: String) -> String {
        String(format: "Power matching (%@): gain %.3f, offset %+.1f W, trainer warmth %.0f kJ, fade guard %.0f s, %d measurements",
               label, value.gain, value.offset, value.warmth, value.fadeSeconds, value.measurements)
    }
    public static func holdStarted(command: Int) -> String { "Fade guard holding at \(command) W" }
    public static func holdEnded(seconds: Double, command: Int) -> String {
        "Fade guard held \(Int(max(0, seconds).rounded())) s at \(command) W"
    }
}

/// Event text and throttling only; never feeds anything back into trainer control.
public struct TrainingMatchingLog: Sendable {
    public static let pairInterval = 30.0
    private var lastStep: String?
    private var wasFading = false
    private var holdStart = 0.0, lastPair = -Double.infinity
    private var holdCommand: Int?
    public init() {}
    public mutating func update(step: String?, label: String, snapshot: PowerMatchingSnapshot,
                                fading: Bool, command: Int?, at time: Double) -> [String] {
        guard time.isFinite else { return [] }
        var messages: [String] = []
        if let step, lastStep != step {
            lastStep = step; messages.append(PowerMatchingLog.summary(snapshot, label: label))
        }
        if fading && !wasFading {
            holdStart = time
            if time - lastPair >= Self.pairInterval, let command {
                lastPair = time; holdCommand = command
                messages.append(PowerMatchingLog.holdStarted(command: command))
            }
        } else if !fading && wasFading, let command = holdCommand {
            messages.append(PowerMatchingLog.holdEnded(seconds: time - holdStart, command: command)); holdCommand = nil
        }
        wasFading = fading
        return messages
    }
}
