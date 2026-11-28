import Foundation

public struct PeriodSummary: Equatable, Sendable {
    public let squats: Int
    public let sessions: Int
    public let activeSeconds: TimeInterval

    public init(squats: Int = 0, sessions: Int = 0, activeSeconds: TimeInterval = 0) {
        self.squats = squats
        self.sessions = sessions
        self.activeSeconds = activeSeconds
    }
}

public struct DailyStatPoint: Identifiable, Equatable, Sendable {
    public let id: String
    public let date: Date
    public let squats: Int
    public let activeMinutes: Double

    public init(id: String, date: Date, squats: Int, activeMinutes: Double) {
        self.id = id
        self.date = date
        self.squats = squats
        self.activeMinutes = activeMinutes
    }
}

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

    /// Aggregates squats, sessions, and active seconds over the last `dayCount` UTC days (including `now`).
    public func summary(lastDays dayCount: Int, endingAt now: Date) -> PeriodSummary {
        guard dayCount > 0 else { return PeriodSummary() }
        var squats = 0
        var sessions = 0
        var activeSeconds: TimeInterval = 0

        for offset in 0..<dayCount {
            guard let dayDate = UTCDay.calendar.date(byAdding: .day, value: -offset, to: now) else { continue }
            let key = UTCDay.key(for: dayDate)
            if let rec = days[key] {
                squats += rec.squatCount
                sessions += rec.sessionCount
                activeSeconds += rec.activeSeconds
            }
        }
        return PeriodSummary(squats: squats, sessions: sessions, activeSeconds: activeSeconds)
    }

    /// Returns chronological daily stat points for the last `dayCount` UTC days (including `now`),
    /// zero-filling days with no recorded activity so line charts stay continuous.
    public func dailySeries(lastDays dayCount: Int, endingAt now: Date) -> [DailyStatPoint] {
        guard dayCount > 0 else { return [] }
        let startOfToday = UTCDay.calendar.startOfDay(for: now)
        var points: [DailyStatPoint] = []
        points.reserveCapacity(dayCount)

        for offset in stride(from: dayCount - 1, through: 0, by: -1) {
            guard let dayDate = UTCDay.calendar.date(byAdding: .day, value: -offset, to: startOfToday) else { continue }
            let key = UTCDay.key(for: dayDate)
            let rec = days[key]
            points.append(
                DailyStatPoint(
                    id: key,
                    date: dayDate,
                    squats: rec?.squatCount ?? 0,
                    activeMinutes: (rec?.activeSeconds ?? 0) / 60.0
                )
            )
        }
        return points
    }
}
