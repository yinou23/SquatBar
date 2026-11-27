import Foundation

public struct TimeConstants: Equatable, Sendable {
    public let drainPercentPerSecond: Double
    public let recoverPercentPerSecond: Double
    public let idlePauseThresholdSeconds: TimeInterval
    public let idleRecoveryThresholdSeconds: TimeInterval
    public let soundRepeatIntervalSeconds: TimeInterval

    public init(
        drainPercentPerSecond: Double,
        recoverPercentPerSecond: Double,
        idlePauseThresholdSeconds: TimeInterval,
        idleRecoveryThresholdSeconds: TimeInterval,
        soundRepeatIntervalSeconds: TimeInterval
    ) {
        self.drainPercentPerSecond = drainPercentPerSecond
        self.recoverPercentPerSecond = recoverPercentPerSecond
        self.idlePauseThresholdSeconds = idlePauseThresholdSeconds
        self.idleRecoveryThresholdSeconds = idleRecoveryThresholdSeconds
        self.soundRepeatIntervalSeconds = soundRepeatIntervalSeconds
    }

    /// Standard production rates: -1%/min drain, 3m pause, 10m recovery start, +1%/min recovery, 15m sound repeat.
    public static let normal = TimeConstants(
        drainPercentPerSecond: 1.0 / 60.0,
        recoverPercentPerSecond: 1.0 / 60.0,
        idlePauseThresholdSeconds: 180,
        idleRecoveryThresholdSeconds: 600,
        soundRepeatIntervalSeconds: 900
    )

    /// Test mode: 5%/sec drain and recovery (full cycle in 20s), 3s pause, 10s recovery wait, 15s sound repeat.
    public static let test = TimeConstants(
        drainPercentPerSecond: 5.0,
        recoverPercentPerSecond: 5.0,
        idlePauseThresholdSeconds: 3,
        idleRecoveryThresholdSeconds: 10,
        soundRepeatIntervalSeconds: 15
    )
}

public enum Exercise: String, Codable, CaseIterable, Sendable {
    case squat

    public var vitalityPerRep: Double {
        switch self {
        case .squat:
            return 5.0
        }
    }
}
