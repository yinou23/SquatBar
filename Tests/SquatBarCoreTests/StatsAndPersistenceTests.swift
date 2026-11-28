import Foundation
import Testing
@testable import SquatBarCore

@Suite("StatsAndPersistence")
struct StatsAndPersistenceTests {

    private func utcDate(_ year: Int, _ month: Int, _ day: Int, _ hour: Int, _ minute: Int, _ second: Int) -> Date {
        var comps = DateComponents()
        comps.calendar = UTCDay.calendar
        comps.timeZone = TimeZone(secondsFromGMT: 0)
        comps.year = year
        comps.month = month
        comps.day = day
        comps.hour = hour
        comps.minute = minute
        comps.second = second
        return comps.date!
    }

    @Test func utcDayRolloverSplitsActiveSecondsAndCheckIns() {
        var book = StatsBook()
        let beforeMidnight = utcDate(2026, 11, 27, 23, 59, 59)
        let afterMidnight = utcDate(2026, 11, 28, 0, 0, 0)

        book.recordActive(seconds: 10, at: beforeMidnight)
        book.recordActive(seconds: 25, at: afterMidnight)
        book.recordCheckIn(exercise: .squat, count: 10, vitalityGain: 50, at: afterMidnight)

        #expect(book.days["2026-11-27"]?.activeSeconds == 10)
        #expect(book.days["2026-11-27"]?.squatCount == 0)
        #expect(book.days["2026-11-28"]?.activeSeconds == 25)
        #expect(book.days["2026-11-28"]?.squatCount == 10)
        #expect(book.days["2026-11-28"]?.sessionCount == 1)
    }

    @Test func checkInCountsFullyWhenVitalityCappedAndUndoReverts() {
        var book = StatsBook()
        let now = utcDate(2026, 11, 27, 14, 0, 0)

        book.recordCheckIn(exercise: .squat, count: 10, vitalityGain: 0, at: now)
        #expect(book.days["2026-11-27"]?.squatCount == 10)
        #expect(book.days["2026-11-27"]?.sessionCount == 1)

        let undone = book.undoLastCheckIn(on: "2026-11-27", at: now)
        #expect(undone?.count == 10)
        #expect(book.days["2026-11-27"]?.squatCount == 0)
        #expect(book.days["2026-11-27"]?.sessionCount == 0)
        #expect(book.days["2026-11-27"]?.checkIns.count == 0)
    }

    @Test func exerciseStreakWithSkipRuleAndPendingToday() {
        let days: [String: DailyRecord] = [
            "2026-11-23": DailyRecord(date: "2026-11-23", squatCount: 0, activeSeconds: 3600),
            "2026-11-24": DailyRecord(date: "2026-11-24", squatCount: 10, activeSeconds: 3600),
            // 2026-11-25 missing (no computer use -> skipped)
            "2026-11-26": DailyRecord(date: "2026-11-26", squatCount: 20, activeSeconds: 1800),
            "2026-11-27": DailyRecord(date: "2026-11-27", squatCount: 0, activeSeconds: 600)
        ]

        // Today pending does not break streak: Nov 26 + Nov 24 = 2
        #expect(StreakCalculator.exerciseStreak(days: days, todayKey: "2026-11-27") == 2)

        // If today has squats -> extends to 3
        var daysWithToday = days
        daysWithToday["2026-11-27"]?.squatCount = 10
        #expect(StreakCalculator.exerciseStreak(days: daysWithToday, todayKey: "2026-11-27") == 3)

        // If yesterday had computer use and 0 squats -> breaks streak
        var broken = days
        broken["2026-11-26"]?.squatCount = 0
        #expect(StreakCalculator.exerciseStreak(days: broken, todayKey: "2026-11-27") == 0)
    }

    @Test func survivalStreakWithSkipRuleAndHitZero() {
        var days: [String: DailyRecord] = [
            "2026-11-23": DailyRecord(date: "2026-11-23", activeSeconds: 3600, hitZero: true),
            "2026-11-24": DailyRecord(date: "2026-11-24", activeSeconds: 3600, hitZero: false),
            // 2026-11-25 missing (skipped)
            "2026-11-26": DailyRecord(date: "2026-11-26", activeSeconds: 1800, hitZero: false),
            "2026-11-27": DailyRecord(date: "2026-11-27", activeSeconds: 600, hitZero: false)
        ]

        // Nov 27 + Nov 26 + Nov 24 = 3
        #expect(StreakCalculator.survivalStreak(days: days, todayKey: "2026-11-27") == 3)

        // If today hits zero -> immediately drops to 0
        days["2026-11-27"]?.hitZero = true
        #expect(StreakCalculator.survivalStreak(days: days, todayKey: "2026-11-27") == 0)

        // Longest survival streak across history is still 2 (Nov 24 + Nov 26, skipping Nov 25)
        #expect(StreakCalculator.longestSurvivalStreak(days: days) == 2)
    }

    @Test func longestExerciseStreakAcrossHistoryWithGaps() {
        let days: [String: DailyRecord] = [
            "2026-11-10": DailyRecord(date: "2026-11-10", squatCount: 10, activeSeconds: 1000),
            "2026-11-11": DailyRecord(date: "2026-11-11", squatCount: 20, activeSeconds: 1000),
            // 2026-11-12 missing (skipped)
            "2026-11-13": DailyRecord(date: "2026-11-13", squatCount: 10, activeSeconds: 1000),
            "2026-11-14": DailyRecord(date: "2026-11-14", squatCount: 0, activeSeconds: 1000), // breaks
            "2026-11-15": DailyRecord(date: "2026-11-15", squatCount: 10, activeSeconds: 1000)
        ]
        #expect(StreakCalculator.longestExerciseStreak(days: days) == 3)
    }

    @Test func periodSummaryLastWeekAndLastMonth() {
        let now = utcDate(2026, 11, 27, 15, 0, 0)
        var book = StatsBook()
        // Inside 7-day window (Nov 21..Nov 27)
        book.days["2026-11-27"] = DailyRecord(date: "2026-11-27", squatCount: 20, sessionCount: 2, activeSeconds: 3600)
        book.days["2026-11-22"] = DailyRecord(date: "2026-11-22", squatCount: 10, sessionCount: 1, activeSeconds: 1800)
        // Outside 7-day window, inside 30-day window (Oct 29..Nov 27)
        book.days["2026-11-05"] = DailyRecord(date: "2026-11-05", squatCount: 30, sessionCount: 3, activeSeconds: 7200)
        // Outside 30-day window
        book.days["2026-10-01"] = DailyRecord(date: "2026-10-01", squatCount: 50, sessionCount: 5, activeSeconds: 9000)

        let week = book.summary(lastDays: 7, endingAt: now)
        #expect(week == PeriodSummary(squats: 30, sessions: 3, activeSeconds: 5400))

        let month = book.summary(lastDays: 30, endingAt: now)
        #expect(month == PeriodSummary(squats: 60, sessions: 6, activeSeconds: 12600))

        #expect(book.lifetimeSquats == 110)
        #expect(book.lifetimeActiveSeconds == 21600)

        let weekSeries = book.dailySeries(lastDays: 7, endingAt: now)
        #expect(weekSeries.count == 7)
        #expect(weekSeries.first?.id == "2026-11-21")
        #expect(weekSeries.last?.id == "2026-11-27")
        #expect(weekSeries.last?.squats == 20)
        #expect(abs((weekSeries.last?.activeMinutes ?? 0) - 60.0) < 1e-6)
        // Missing day zero-filled
        #expect(weekSeries[0].squats == 0)
        #expect(weekSeries[0].activeMinutes == 0)
    }

    @Test func jsonStoreRoundTripAndOfflineReconciliation() throws {
        let tmpDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("SquatBarTests-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: tmpDir) }

        let fileURL = tmpDir.appendingPathComponent("stats.json")
        let store = FileJSONStore(fileURL: fileURL)

        #expect(try store.load() == nil)

        let savedAt = utcDate(2026, 11, 27, 12, 0, 0)
        let state = PersistedState(
            vitality: 40.0,
            vitalityUpdatedAt: savedAt,
            lastDailyReminderDate: "2026-11-26",
            days: [
                "2026-11-27": DailyRecord(
                    date: "2026-11-27",
                    squatCount: 10,
                    sessionCount: 1,
                    activeSeconds: 3600,
                    hitZero: false,
                    updatedAt: savedAt,
                    checkIns: [CheckInRecord(exercise: .squat, count: 10, vitalityGain: 50, at: savedAt)]
                )
            ]
        )
        try store.save(state)

        let loaded = try store.load()
        #expect(loaded == state)

        // Reconcile 20 minutes offline -> 15 minutes of recovery at +2%/min (+30%) -> 70%
        let relaunchAt = utcDate(2026, 11, 27, 12, 20, 0)
        var engine = VitalityEngine(state: EngineState(vitality: loaded!.vitality))
        engine.reconcileAbsence(seconds: relaunchAt.timeIntervalSince(loaded!.vitalityUpdatedAt), constants: .normal)
        #expect(abs(engine.state.vitality - 70.0) < 1e-6)

        // Decoding JSON with missing optional fields succeeds with defaults
        let minimalJSON = """
        {
          "vitality": 75.5,
          "vitalityUpdatedAt": "2026-11-27T12:00:00Z",
          "days": {
            "2026-11-27": {
              "date": "2026-11-27"
            }
          }
        }
        """.data(using: .utf8)!
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let decoded = try decoder.decode(PersistedState.self, from: minimalJSON)
        #expect(decoded.schemaVersion == 1)
        #expect(decoded.user == "local")
        #expect(decoded.vitality == 75.5)
        #expect(decoded.days["2026-11-27"]?.squatCount == 0)
    }
}
