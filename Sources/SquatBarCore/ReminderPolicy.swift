import Foundation

public enum BannerKind: Equatable, Sendable {
    case lowHealth(Int)
    case dailyReminder
}

public enum ReminderEvent: Equatable, Sendable {
    case playSound(String, times: Int)
    case showBanner(BannerKind)
    case dailyNudge
}

public struct ReminderPolicy: Equatable, Sendable {
    public var soundEnabled: Bool
    public var lastDailyReminderDate: String?
    public private(set) var isDailyNudgeActive: Bool
    public private(set) var dailyNudgeDate: String?
    public private(set) var secondsSinceLastSound: TimeInterval

    public init(
        soundEnabled: Bool = true,
        lastDailyReminderDate: String? = nil,
        isDailyNudgeActive: Bool = false,
        dailyNudgeDate: String? = nil,
        secondsSinceLastSound: TimeInterval = 0
    ) {
        self.soundEnabled = soundEnabled
        self.lastDailyReminderDate = lastDailyReminderDate
        self.isDailyNudgeActive = isDailyNudgeActive
        self.dailyNudgeDate = dailyNudgeDate
        self.secondsSinceLastSound = secondsSinceLastSound
    }

    /// Evaluate reminder triggers for the current tick.
    @discardableResult
    public mutating func evaluate(
        engineState: EngineState,
        engineEvents: [EngineEvent],
        todaySquatCount: Int,
        now: Date,
        dt: TimeInterval,
        constants: TimeConstants = .normal
    ) -> [ReminderEvent] {
        var output: [ReminderEvent] = []
        let todayKey = UTCDay.key(for: now)

        // Clear daily nudge if the UTC day has rolled over.
        if isDailyNudgeActive, let nudgeDate = dailyNudgeDate, nudgeDate != todayKey {
            isDailyNudgeActive = false
            dailyNudgeDate = nil
        }

        // 1. Threshold crossings:
        //    40% -> Tink x1
        //    20% -> Tink x2
        //    10% -> Banner warning
        //     5% -> Banner warning
        //     0% -> Pop x1
        var firedThresholdSound = false
        for event in engineEvents {
            if case .crossedThreshold(let threshold) = event {
                switch threshold {
                case 40:
                    firedThresholdSound = true
                    secondsSinceLastSound = 0
                    if soundEnabled {
                        output.append(.playSound("Tink", times: 1))
                    }
                case 20:
                    firedThresholdSound = true
                    secondsSinceLastSound = 0
                    if soundEnabled {
                        output.append(.playSound("Tink", times: 2))
                    }
                case 10, 5:
                    output.append(.showBanner(.lowHealth(threshold)))
                case 0:
                    firedThresholdSound = true
                    secondsSinceLastSound = 0
                    if soundEnabled {
                        output.append(.playSound("Pop", times: 1))
                    }
                default:
                    break
                }
            }
        }

        // 2. Repeating soft sound every 15 min (or 15s in test mode) while 0% < vitality <= 40% and Counting.
        // At 0%, only the initial threshold sound plays (no continuous repeats).
        if engineState.roundedVitality > 40.0 || engineState.roundedVitality <= 0.0 {
            secondsSinceLastSound = 0
        } else if !firedThresholdSound && engineState.activityState.isCounting && dt > 0 {
            secondsSinceLastSound += dt
            if secondsSinceLastSound >= constants.soundRepeatIntervalSeconds {
                secondsSinceLastSound -= constants.soundRepeatIntervalSeconds
                if soundEnabled {
                    output.append(.playSound("Pop", times: 1))
                }
            }
        }

        // 3. Daily 23:00 UTC reminder: check on every tick in [23:00, 23:01) UTC,
        // fire a banner + icon nudge on the first tick where the user is Counting and has 0 squats today.
        if UTCDay.isInDailyReminderWindow(now),
           lastDailyReminderDate != todayKey,
           todaySquatCount == 0,
           engineState.activityState.isCounting {
            lastDailyReminderDate = todayKey
            isDailyNudgeActive = true
            dailyNudgeDate = todayKey
            output.append(.dailyNudge)
            output.append(.showBanner(.dailyReminder))
        }

        return output
    }

    public mutating func onCheckIn() {
        secondsSinceLastSound = 0
        isDailyNudgeActive = false
        dailyNudgeDate = nil
    }

    public mutating func dismissDailyNudge() {
        isDailyNudgeActive = false
        dailyNudgeDate = nil
    }
}
