import Foundation
import Testing
@testable import SquatBarCore

@Suite("VitalityEngine")
struct VitalityEngineTests {

    @Test func drainNormalRateAndClampAtZero() {
        var engine = VitalityEngine(state: EngineState(vitality: 100))
        let active = ActivitySample(secondsSinceInput: 10)

        // 60 seconds active -> -1%
        engine.tick(sample: active, dt: 60, constants: .normal)
        #expect(abs(engine.state.vitality - 99.0) < 1e-6)
        #expect(engine.state.activityState == .counting)
        #expect(abs(engine.state.sittingSeconds - 60) < 1e-6)

        // 99 more minutes -> 0%
        let events = engine.tick(sample: active, dt: 99 * 60, constants: .normal)
        #expect(abs(engine.state.vitality - 0.0) < 1e-6)
        #expect(engine.state.stage == .dead)
        #expect(events.contains(.hitZero))

        // Further active time clamps at 0% and does not re-fire hitZero
        let extraEvents = engine.tick(sample: active, dt: 60, constants: .normal)
        #expect(abs(engine.state.vitality - 0.0) < 1e-6)
        #expect(!extraEvents.contains(.hitZero))
    }

    @Test func videoOnlyActivityDrainsAndSetsCountingVideo() {
        var engine = VitalityEngine(state: EngineState(vitality: 80))
        let video = ActivitySample(secondsSinceInput: 500, hasDisplayAssertion: true)

        engine.tick(sample: video, dt: 60, constants: .normal)
        #expect(engine.state.activityState == .countingVideo)
        #expect(abs(engine.state.vitality - 79.0) < 1e-6)
        #expect(abs(engine.state.sittingSeconds - 60) < 1e-6)
    }

    @Test func testModeDrainAndRecoverySpeed() {
        var engine = VitalityEngine(state: EngineState(vitality: 100))
        let active = ActivitySample(secondsSinceInput: 0)

        // 5%/s in test mode -> 10s drains 50%
        engine.tick(sample: active, dt: 10, constants: .test)
        #expect(abs(engine.state.vitality - 50.0) < 1e-6)

        // Idle pause starts at 3s (refunds 3s * 5%/s = 15% -> 65%), recovery starts at 10s
        let idle = ActivitySample(secondsSinceInput: 3)
        // 7s more idle (total 10s since input) -> just hitting 10s
        engine.tick(sample: idle, dt: 7, constants: .test)
        #expect(abs(engine.state.vitality - 65.0) < 1e-6)
        #expect(engine.state.activityState == .recovering)

        // 3s more idle at 5%/s -> +15% -> 80%
        engine.tick(sample: idle, dt: 3, constants: .test)
        #expect(abs(engine.state.vitality - 80.0) < 1e-6)
    }

    @Test func pauseHoldRefundsThreePercentAndInputResetsIdleCounter() {
        var engine = VitalityEngine(state: EngineState(vitality: 60))
        let active = ActivitySample(secondsSinceInput: 0)
        let idle = ActivitySample(secondsSinceInput: 180)

        // Active for 3 minutes (drains 3% to 57%, sitting 180s)
        engine.tick(sample: active, dt: 180, constants: .normal)
        #expect(abs(engine.state.vitality - 57.0) < 1e-6)

        // Idle for 1 minute (total 4 min since last input -> paused, refunds +3% back to 60%, sitting stays frozen)
        engine.tick(sample: idle, dt: 60, constants: .normal)
        #expect(engine.state.activityState == .paused)
        #expect(abs(engine.state.vitality - 60.0) < 1e-6)
        #expect(abs(engine.state.sittingSeconds - 180) < 1e-6)

        // Mouse nudge at minute 4 resets idle counter
        engine.tick(sample: active, dt: 1, constants: .normal)
        #expect(engine.state.activityState == .counting)
        #expect(abs(engine.state.idleSeconds - 0) < 1e-6)

        // Idle again for 1 minute (total 4 min after nudge) -> still paused, NOT recovering
        engine.tick(sample: idle, dt: 60, constants: .normal)
        #expect(engine.state.activityState == .paused)
    }

    @Test func deathDuringThreeMinuteGracePeriodIsRevertedOnPause() {
        var engine = VitalityEngine(state: EngineState(vitality: 2.0, activityState: .counting))
        let active = ActivitySample(secondsSinceInput: 0)
        let idle = ActivitySample(secondsSinceInput: 180)

        // User walks away at 2%; 2 minutes later vitality hits 0% inside the 3-min grace window
        let hitEvents = engine.tick(sample: active, dt: 120, constants: .normal)
        #expect(hitEvents.contains(.hitZero))
        #expect(engine.state.stage == .dead)
        #expect(engine.state.gracePeriodHitZero)

        // 1 minute later (total 3 min idle), app enters Paused -> refunds +3% and reverts grace death!
        let pauseEvents = engine.tick(sample: idle, dt: 1, constants: .normal)
        #expect(pauseEvents.contains(.revertedGraceHitZero))
        #expect(abs(engine.state.vitality - 3.0) < 1e-6)
        #expect(engine.state.stage == .critical)
        #expect(engine.state.armedThresholds.contains(0))

        // If user stays active past 3 min after hitting 0%, death is NOT reverted on later pause
        var realDeath = VitalityEngine(state: EngineState(vitality: 1.0, activityState: .counting))
        _ = realDeath.tick(sample: active, dt: 60, constants: .normal) // hits 0%
        _ = realDeath.tick(sample: active, dt: 200, constants: .normal) // > 3 min active at 0%
        let laterPause = realDeath.tick(sample: idle, dt: 1, constants: .normal)
        #expect(!laterPause.contains(.revertedGraceHitZero))
        #expect(abs(realDeath.state.vitality - 3.0) < 1e-6)
    }

    @Test func recoveryAfterFiveMinutesIdleAndCapAt100() {
        var engine = VitalityEngine(state: EngineState(vitality: 50, activityState: .counting, sittingSeconds: 1800))
        let idle = ActivitySample(secondsSinceInput: 180)

        // 12 minutes of paused ticks after the initial 3 min grace (15 min total idle):
        // +3% pause refund + 10 min recovery at +2%/min (+20%) = 73%
        for _ in 0..<(12 * 60) {
            engine.tick(sample: idle, dt: 1, constants: .normal)
        }
        #expect(engine.state.activityState == .recovering)
        #expect(abs(engine.state.vitality - 73.0) < 1e-4)
        #expect(abs(engine.state.sittingSeconds - 0) < 1e-6)

        // 30 more minutes idle -> capped at 100%
        engine.tick(sample: idle, dt: 1800, constants: .normal)
        #expect(abs(engine.state.vitality - 100.0) < 1e-6)
    }

    @Test func videoStopStartsIdleFromZero() {
        var engine = VitalityEngine(state: EngineState(vitality: 50))
        let video = ActivitySample(secondsSinceInput: 1200, hasDisplayAssertion: true)
        engine.tick(sample: video, dt: 10, constants: .normal)
        #expect(engine.state.activityState == .countingVideo)

        // Video stops: should enter paused, NOT immediately recover
        let idle = ActivitySample(secondsSinceInput: 1201, hasDisplayAssertion: false)
        engine.tick(sample: idle, dt: 1, constants: .normal)
        #expect(engine.state.activityState == .paused)
        #expect(abs(engine.state.idleSeconds - 1) < 1e-6)
    }

    @Test func awayIgnoresVideoAssertionAndReconcileAbsence() {
        var engine = VitalityEngine(state: EngineState(vitality: 40, sittingSeconds: 1200))
        let lockedWithVideo = ActivitySample(secondsSinceInput: 0, hasDisplayAssertion: true, isAway: true)

        engine.tick(sample: lockedWithVideo, dt: 120, constants: .normal)
        #expect(engine.state.activityState == .away)
        #expect(abs(engine.state.vitality - 40.0) < 1e-6)

        // Absence < 5 min changes nothing and preserves sittingSeconds
        engine.reconcileAbsence(seconds: 4 * 60, constants: .normal)
        #expect(abs(engine.state.vitality - 40.0) < 1e-6)
        #expect(abs(engine.state.sittingSeconds - 1200) < 1e-6)

        // Absence of 15 min -> 10 min recovery at +2%/min (+20%) and resets sittingSeconds
        engine.reconcileAbsence(seconds: 15 * 60, constants: .normal)
        #expect(abs(engine.state.vitality - 60.0) < 1e-6)
        #expect(abs(engine.state.sittingSeconds - 0) < 1e-6)
    }

    @Test func stageBoundariesAndThresholdRearming() {
        #expect(VitalityStage.from(vitality: 100) == .energetic)
        #expect(VitalityStage.from(vitality: 50.01) == .energetic)
        #expect(VitalityStage.from(vitality: 50.0) == .worried)
        #expect(VitalityStage.from(vitality: 40.01) == .worried)
        #expect(VitalityStage.from(vitality: 40.0) == .squatTime)
        #expect(VitalityStage.from(vitality: 20.01) == .squatTime)
        #expect(VitalityStage.from(vitality: 20.0) == .critical)
        #expect(VitalityStage.from(vitality: 0.01) == .critical)
        #expect(VitalityStage.from(vitality: 0.0) == .dead)

        var engine = VitalityEngine(state: EngineState(vitality: 41))
        let active = ActivitySample(secondsSinceInput: 0)

        // Cross 40% once
        let e1 = engine.tick(sample: active, dt: 60, constants: .normal)
        #expect(e1.contains(.crossedThreshold(40)))

        // Drain further to 39% -> does not re-fire 40%
        let e2 = engine.tick(sample: active, dt: 60, constants: .normal)
        #expect(!e2.contains(.crossedThreshold(40)))

        // Recover to 40% (not above: 5.5 min absence = +1%) -> still not re-armed
        engine.reconcileAbsence(seconds: 330, constants: .normal) // +1% -> 40%
        let e3 = engine.tick(sample: active, dt: 60, constants: .normal) // 39%
        #expect(!e3.contains(.crossedThreshold(40)))

        // Recover above 40% (6.5 min absence = +3% -> 42%) -> re-armed!
        engine.reconcileAbsence(seconds: 390, constants: .normal) // +3% -> 42%
        let e4 = engine.tick(sample: active, dt: 120, constants: .normal) // 40%
        #expect(e4.contains(.crossedThreshold(40)))
    }

    @Test func squatCheckInCappingAndPreview() {
        var engine = VitalityEngine(state: EngineState(vitality: 90, sittingSeconds: 600))
        #expect(abs(engine.previewGain(.squat, count: 10) - 10.0) < 1e-6)
        #expect(abs(engine.previewGain(.squat, count: 20) - 10.0) < 1e-6)

        let res = engine.checkIn(.squat, count: 10)
        #expect(abs(res.actualVitalityGain - 10.0) < 1e-6)
        #expect(abs(res.newVitality - 100.0) < 1e-6)
        #expect(abs(engine.state.sittingSeconds - 0) < 1e-6)

        // From 20%, 10 squats -> 70%, 20 squats -> 100%
        engine = VitalityEngine(state: EngineState(vitality: 20))
        let res10 = engine.checkIn(.squat, count: 10)
        #expect(abs(res10.actualVitalityGain - 50.0) < 1e-6)
        #expect(abs(res10.newVitality - 70.0) < 1e-6)

        engine = VitalityEngine(state: EngineState(vitality: 0))
        let res20 = engine.checkIn(.squat, count: 20)
        #expect(abs(res20.actualVitalityGain - 100.0) < 1e-6)
        #expect(abs(res20.newVitality - 100.0) < 1e-6)
        #expect(engine.state.armedThresholds == Set([40, 20, 10, 5, 0]))
    }
}
