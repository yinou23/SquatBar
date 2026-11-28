import Foundation
import Testing
@testable import SquatBarCore

@Suite("ReminderPolicy")
struct ReminderPolicyTests {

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

    @Test func thresholdSoundsBannersAndMute() {
        var policy = ReminderPolicy(soundEnabled: true)
        let now = utcDate(2026, 11, 27, 15, 0, 0)

        let e40 = policy.evaluate(
            engineState: EngineState(vitality: 40, activityState: .counting),
            engineEvents: [.crossedThreshold(40)],
            todaySquatCount: 0,
            now: now,
            dt: 1
        )
        #expect(e40 == [.playSound("Tink", times: 1)])

        let e20 = policy.evaluate(
            engineState: EngineState(vitality: 20, activityState: .counting),
            engineEvents: [.crossedThreshold(20)],
            todaySquatCount: 0,
            now: now,
            dt: 1
        )
        #expect(e20 == [.playSound("Tink", times: 2)])

        let e10 = policy.evaluate(
            engineState: EngineState(vitality: 10, activityState: .counting),
            engineEvents: [.crossedThreshold(10)],
            todaySquatCount: 0,
            now: now,
            dt: 1
        )
        #expect(e10 == [.showBanner(.lowHealth(10))])

        let e5 = policy.evaluate(
            engineState: EngineState(vitality: 5, activityState: .counting),
            engineEvents: [.crossedThreshold(5)],
            todaySquatCount: 0,
            now: now,
            dt: 1
        )
        #expect(e5 == [.showBanner(.lowHealth(5))])

        let e0 = policy.evaluate(
            engineState: EngineState(vitality: 0, activityState: .counting),
            engineEvents: [.crossedThreshold(0), .hitZero],
            todaySquatCount: 0,
            now: now,
            dt: 1
        )
        #expect(e0 == [.playSound("Pop", times: 1)])

        // Muted -> no sound, but banners still show
        policy.soundEnabled = false
        let muted40 = policy.evaluate(
            engineState: EngineState(vitality: 40, activityState: .counting),
            engineEvents: [.crossedThreshold(40)],
            todaySquatCount: 0,
            now: now,
            dt: 1
        )
        #expect(muted40 == [])

        let muted10 = policy.evaluate(
            engineState: EngineState(vitality: 10, activityState: .counting),
            engineEvents: [.crossedThreshold(10)],
            todaySquatCount: 0,
            now: now,
            dt: 1
        )
        #expect(muted10 == [.showBanner(.lowHealth(10))])
    }

    @Test func repeatSoundPausesWhenNotCountingAndResetsOnCheckIn() {
        var policy = ReminderPolicy(soundEnabled: true)
        let now = utcDate(2026, 11, 27, 15, 0, 0)
        let countingLow = EngineState(vitality: 35, activityState: .counting)
        let pausedLow = EngineState(vitality: 35, activityState: .paused)

        // 10 min counting -> no repeat yet
        let r1 = policy.evaluate(engineState: countingLow, engineEvents: [], todaySquatCount: 0, now: now, dt: 600)
        #expect(r1 == [])

        // 10 min paused -> timer does not advance
        let r2 = policy.evaluate(engineState: pausedLow, engineEvents: [], todaySquatCount: 0, now: now, dt: 600)
        #expect(r2 == [])

        // 5 more min counting -> hits 15 min -> Pop!
        let r3 = policy.evaluate(engineState: countingLow, engineEvents: [], todaySquatCount: 0, now: now, dt: 300)
        #expect(r3 == [.playSound("Pop", times: 1)])

        // Advance 10 min, then check-in resets timer
        _ = policy.evaluate(engineState: countingLow, engineEvents: [], todaySquatCount: 0, now: now, dt: 600)
        policy.onCheckIn()
        let r4 = policy.evaluate(engineState: countingLow, engineEvents: [], todaySquatCount: 10, now: now, dt: 600)
        #expect(r4 == [])

        // At 0%, sound plays once on crossing and does NOT repeat
        let deadState = EngineState(vitality: 0, activityState: .counting)
        let rDeadCross = policy.evaluate(engineState: deadState, engineEvents: [.crossedThreshold(0), .hitZero], todaySquatCount: 0, now: now, dt: 1)
        #expect(rDeadCross == [.playSound("Pop", times: 1)])
        let rDeadLater = policy.evaluate(engineState: deadState, engineEvents: [], todaySquatCount: 0, now: now, dt: 1800)
        #expect(rDeadLater == [])
    }

    @Test func dailyReminderFiresBannerOnFirstCountingTickInWindow() {
        var policy = ReminderPolicy(soundEnabled: true)
        let paused = EngineState(vitality: 80, activityState: .paused)
        let counting = EngineState(vitality: 80, activityState: .counting)

        // 23:00:00 UTC -> user is paused, does not fire
        let t0 = utcDate(2026, 11, 27, 23, 0, 0)
        let e0 = policy.evaluate(engineState: paused, engineEvents: [], todaySquatCount: 0, now: t0, dt: 1)
        #expect(e0 == [])
        #expect(!policy.isDailyNudgeActive)

        // 23:00:30 UTC -> user becomes active (Counting) inside [23:00, 23:01) -> fires nudge + banner!
        let t1 = utcDate(2026, 11, 27, 23, 0, 30)
        let e1 = policy.evaluate(engineState: counting, engineEvents: [], todaySquatCount: 0, now: t1, dt: 1)
        #expect(e1 == [.dailyNudge, .showBanner(.dailyReminder)])
        #expect(policy.isDailyNudgeActive)
        #expect(policy.lastDailyReminderDate == "2026-11-27")

        // 23:00:45 UTC -> already fired today, does not fire again
        let t2 = utcDate(2026, 11, 27, 23, 0, 45)
        let e2 = policy.evaluate(engineState: counting, engineEvents: [], todaySquatCount: 0, now: t2, dt: 1)
        #expect(e2 == [])

        // UTC day rollover clears active nudge
        let nextDay = utcDate(2026, 11, 28, 0, 0, 1)
        _ = policy.evaluate(engineState: counting, engineEvents: [], todaySquatCount: 0, now: nextDay, dt: 1)
        #expect(!policy.isDailyNudgeActive)
    }

    @Test func dailyReminderSkippedWhenAwayForWholeWindowOrHasSquats() {
        var policy = ReminderPolicy(soundEnabled: true)
        let away = EngineState(vitality: 80, activityState: .away)
        let counting = EngineState(vitality: 80, activityState: .counting)

        // Away during 23:00 window
        let tWindow = utcDate(2026, 11, 27, 23, 0, 30)
        #expect(policy.evaluate(engineState: away, engineEvents: [], todaySquatCount: 0, now: tWindow, dt: 1) == [])

        // Counting at 23:05 -> no catch-up
        let tAfter = utcDate(2026, 11, 27, 23, 5, 0)
        #expect(policy.evaluate(engineState: counting, engineEvents: [], todaySquatCount: 0, now: tAfter, dt: 1) == [])

        // If user already did squats today -> does not fire
        #expect(policy.evaluate(engineState: counting, engineEvents: [], todaySquatCount: 10, now: tWindow, dt: 1) == [])
    }
}
