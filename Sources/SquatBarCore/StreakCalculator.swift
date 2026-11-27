import Foundation

public enum StreakCalculator {
    /// Consecutive days with at least 1 squat.
    /// Days with no computer use (`activeSeconds == 0` and no squats, or missing) are skipped.
    /// Today can extend the streak, but cannot break it before the day ends.
    public static func exerciseStreak(days: [String: DailyRecord], todayKey: String) -> Int {
        var streak = 0

        if let today = days[todayKey], today.squatCount >= 1 {
            streak += 1
        }

        let pastKeys = days.keys.filter { $0 < todayKey }.sorted(by: >)
        for key in pastKeys {
            guard let rec = days[key] else { continue }
            if rec.squatCount >= 1 {
                streak += 1
            } else if rec.activeSeconds > 0 {
                // Used the computer on this past day without doing any squats -> streak broken.
                break
            }
            // Otherwise: no computer use on this day -> skip.
        }

        return streak
    }

    /// Consecutive days where vitality never hit 0%.
    /// Days with no computer use (`activeSeconds == 0` and `!hitZero`, or missing) are skipped.
    /// If today hits zero, the streak drops to 0 immediately.
    public static func survivalStreak(days: [String: DailyRecord], todayKey: String) -> Int {
        var streak = 0

        if let today = days[todayKey] {
            if today.hitZero {
                return 0
            }
            if today.activeSeconds > 0 {
                streak += 1
            }
        }

        let pastKeys = days.keys.filter { $0 < todayKey }.sorted(by: >)
        for key in pastKeys {
            guard let rec = days[key] else { continue }
            if rec.hitZero {
                break
            } else if rec.activeSeconds > 0 {
                streak += 1
            }
            // Otherwise: no computer use on this day -> skip.
        }

        return streak
    }

    /// Longest historical exercise streak (consecutive days with >= 1 squat, skipping days with no use).
    public static func longestExerciseStreak(days: [String: DailyRecord]) -> Int {
        var best = 0
        var current = 0

        for key in days.keys.sorted() {
            guard let rec = days[key] else { continue }
            if rec.squatCount >= 1 {
                current += 1
                if current > best { best = current }
            } else if rec.activeSeconds > 0 {
                current = 0
            }
        }
        return best
    }

    /// Longest historical survival streak (consecutive active days without hitting 0%, skipping days with no use).
    public static func longestSurvivalStreak(days: [String: DailyRecord]) -> Int {
        var best = 0
        var current = 0

        for key in days.keys.sorted() {
            guard let rec = days[key] else { continue }
            if rec.hitZero {
                current = 0
            } else if rec.activeSeconds > 0 {
                current += 1
                if current > best { best = current }
            }
        }
        return best
    }
}
