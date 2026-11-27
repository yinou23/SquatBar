import Foundation

public struct StatsBook: Equatable, Sendable {
    public var user: String
    public var days: [String: DailyRecord]

    public init(user: String = "local", days: [String: DailyRecord] = [:]) {
        self.user = user
        self.days = days
    }

    public func record(for date: Date) -> DailyRecord {
        let key = UTCDay.key(for: date)
        return days[key] ?? DailyRecord(user: user, date: key, updatedAt: date)
    }

    public mutating func recordActive(seconds: TimeInterval, at now: Date) {
        guard seconds > 0 else { return }
        let key = UTCDay.key(for: now)
        var rec = days[key] ?? DailyRecord(user: user, date: key, updatedAt: now)
        rec.activeSeconds += seconds
        rec.updatedAt = now
        days[key] = rec
    }

    /// Marks `hitZero` for `now`'s UTC day. Returns `true` if `hitZero` was newly set (was previously false).
    @discardableResult
    public mutating func recordHitZero(at now: Date) -> Bool {
        let key = UTCDay.key(for: now)
        var rec = days[key] ?? DailyRecord(user: user, date: key, updatedAt: now)
        let wasAlreadyDead = rec.hitZero
        rec.hitZero = true
        rec.updatedAt = now
        days[key] = rec
        return !wasAlreadyDead
    }

    /// Reverts `hitZero` on `dateKey` (used when death happened during the 3-minute idle grace window).
    public mutating func revertHitZero(on dateKey: String, at now: Date) {
        guard var rec = days[dateKey] else { return }
        rec.hitZero = false
        rec.updatedAt = now
        days[dateKey] = rec
    }

    @discardableResult
    public mutating func recordCheckIn(
        exercise: Exercise,
        count: Int,
        vitalityGain: Double,
        at now: Date
    ) -> CheckInRecord {
        let key = UTCDay.key(for: now)
        var rec = days[key] ?? DailyRecord(user: user, date: key, updatedAt: now)
        let entry = CheckInRecord(exercise: exercise, count: count, vitalityGain: vitalityGain, at: now)
        if exercise == .squat {
            rec.squatCount += count
        }
        rec.sessionCount += 1
        rec.checkIns.append(entry)
        rec.updatedAt = now
        days[key] = rec
        return entry
    }

    /// Reverts the most recent check-in on `dateKey` if it matches.
    @discardableResult
    public mutating func undoLastCheckIn(on dateKey: String, at now: Date) -> CheckInRecord? {
        guard var rec = days[dateKey], let last = rec.checkIns.popLast() else {
            return nil
        }
        if last.exercise == .squat {
            rec.squatCount = max(0, rec.squatCount - last.count)
        }
        rec.sessionCount = max(0, rec.sessionCount - 1)
        rec.updatedAt = now
        days[dateKey] = rec
        return last
    }

    public func exerciseStreak(at now: Date) -> Int {
        StreakCalculator.exerciseStreak(days: days, todayKey: UTCDay.key(for: now))
    }

    public func survivalStreak(at now: Date) -> Int {
        StreakCalculator.survivalStreak(days: days, todayKey: UTCDay.key(for: now))
    }

    public var lifetimeSquats: Int {
        days.values.reduce(0) { $0 + $1.squatCount }
    }

    public var lifetimeActiveSeconds: TimeInterval {
        days.values.reduce(0) { $0 + $1.activeSeconds }
    }

    public var longestExerciseStreak: Int {
        StreakCalculator.longestExerciseStreak(days: days)
    }

    public var longestSurvivalStreak: Int {
        StreakCalculator.longestSurvivalStreak(days: days)
    }
}
