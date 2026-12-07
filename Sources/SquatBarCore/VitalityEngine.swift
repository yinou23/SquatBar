import Foundation

public enum EngineEvent: Equatable, Sendable {
    case crossedThreshold(Int)
    case stageChanged(from: VitalityStage, to: VitalityStage)
    case hitZero
    case revertedGraceHitZero
}

public struct CheckInResult: Equatable, Sendable {
    public let exercise: Exercise
    public let count: Int
    public let actualVitalityGain: Double
    public let newVitality: Double

    public init(
        exercise: Exercise,
        count: Int,
        actualVitalityGain: Double,
        newVitality: Double
    ) {
        self.exercise = exercise
        self.count = count
        self.actualVitalityGain = actualVitalityGain
        self.newVitality = newVitality
    }
}

public struct EngineState: Codable, Equatable, Sendable {
    public static let thresholds: [Int] = [40, 20, 10, 5, 0]

    public var vitality: Double
    public var activityState: ActivityState
    public var idleSeconds: TimeInterval
    public var sittingSeconds: TimeInterval
    public var armedThresholds: Set<Int>
    public var gracePeriodHitZero: Bool
    public var timeSinceGraceHitZero: TimeInterval

    public var roundedVitality: Double {
        (vitality * 100.0).rounded() / 100.0
    }

    public var stage: VitalityStage {
        VitalityStage.from(vitality: vitality)
    }

    public init(
        vitality: Double = 100.0,
        activityState: ActivityState = .counting,
        idleSeconds: TimeInterval = 0,
        sittingSeconds: TimeInterval = 0,
        armedThresholds: Set<Int>? = nil
    ) {
        let clamped = max(0.0, vitality)
        self.vitality = clamped
        self.activityState = activityState
        self.idleSeconds = max(0, idleSeconds)
        self.sittingSeconds = max(0, sittingSeconds)
        if let armedThresholds {
            self.armedThresholds = armedThresholds
        } else {
            let rounded = (clamped * 100.0).rounded() / 100.0
            self.armedThresholds = Set(Self.thresholds.filter { rounded > Double($0) })
        }
        self.gracePeriodHitZero = false
        self.timeSinceGraceHitZero = 0
    }
}

public enum VitalityFormatter {
    /// Formats vitality for display:
    /// - `<= 100%` or rounded overheal bonus `< 1`: normal integer percentage (e.g. `85%`, `100%`)
    /// - rounded overheal bonus `>= 1`: `100% (+X%)` (e.g. `100% (+11%)`)
    public static func percentageString(for vitality: Double) -> String {
        if vitality > 100.0 {
            let bonus = Int((vitality - 100.0).rounded())
            if bonus >= 1 {
                return "100% (+\(bonus)%)"
            }
            return "100%"
        }
        return "\(Int(max(0.0, vitality).rounded()))%"
    }
}

public struct VitalityEngine: Equatable, Sendable {
    public var state: EngineState

    public init(state: EngineState = EngineState()) {
        self.state = state
    }

    /// Advance the state machine by `dt` seconds with the latest activity sample.
    @discardableResult
    public mutating func tick(
        sample: ActivitySample,
        dt: TimeInterval,
        constants: TimeConstants = .normal
    ) -> [EngineEvent] {
        guard dt > 0 else { return [] }

        let oldStage = state.stage

        if sample.isAway {
            state.activityState = .away
            return []
        }

        let hasPeripheral = sample.secondsSinceInput < constants.idlePauseThresholdSeconds
        let isActive = hasPeripheral || sample.hasDisplayAssertion

        var extraEvents: [EngineEvent] = []

        if isActive {
            state.activityState = hasPeripheral ? .counting : .countingVideo
            state.idleSeconds = 0
            state.sittingSeconds += dt
            state.vitality = max(0.0, state.vitality - dt * constants.drainPercentPerSecond)

            if state.gracePeriodHitZero {
                state.timeSinceGraceHitZero += dt
                if state.timeSinceGraceHitZero >= constants.idlePauseThresholdSeconds {
                    state.gracePeriodHitZero = false
                    state.timeSinceGraceHitZero = 0
                }
            }
        } else {
            // If transitioning out of peripheral-active counting, the user has already
            // been idle for `idlePauseThresholdSeconds` since their last input.
            // Refund the 3-minute grace-period drain (+3% in normal mode) and, if vitality
            // hit 0% during that grace window, revert the death so survival streak stays intact.
            let baseIdle: TimeInterval
            if state.activityState == .counting {
                baseIdle = constants.idlePauseThresholdSeconds
                let refund = constants.idlePauseThresholdSeconds * constants.drainPercentPerSecond
                if state.vitality < 100.0 {
                    state.vitality = min(100.0, state.vitality + refund)
                } else {
                    state.vitality += refund
                }
                if state.gracePeriodHitZero {
                    state.gracePeriodHitZero = false
                    state.timeSinceGraceHitZero = 0
                    extraEvents.append(.revertedGraceHitZero)
                }
            } else if state.activityState == .countingVideo || state.activityState == .away {
                baseIdle = 0
                state.gracePeriodHitZero = false
                state.timeSinceGraceHitZero = 0
            } else {
                baseIdle = state.idleSeconds
            }

            let newIdle = baseIdle + dt
            state.idleSeconds = newIdle

            if newIdle >= constants.idleRecoveryThresholdSeconds {
                state.activityState = .recovering
                state.sittingSeconds = 0
                let recoverSeconds = min(dt, newIdle - constants.idleRecoveryThresholdSeconds)
                if recoverSeconds > 0 && state.vitality < 100.0 {
                    state.vitality = min(100.0, state.vitality + recoverSeconds * constants.recoverPercentPerSecond)
                }
            } else {
                state.activityState = .paused
            }
        }

        return extraEvents + evaluateTransitions(oldStage: oldStage)
    }

    /// Reconcile an absence (sleep, screen lock, or app closed offline duration).
    @discardableResult
    public mutating func reconcileAbsence(
        seconds: TimeInterval,
        constants: TimeConstants = .normal
    ) -> [EngineEvent] {
        guard seconds > 0 else { return [] }

        let oldStage = state.stage

        if seconds >= constants.idleRecoveryThresholdSeconds {
            let recoverSeconds = seconds - constants.idleRecoveryThresholdSeconds
            if state.vitality < 100.0 {
                state.vitality = min(100.0, state.vitality + recoverSeconds * constants.recoverPercentPerSecond)
            }
            state.sittingSeconds = 0
            state.idleSeconds = 0
        } else {
            state.idleSeconds = 0
        }

        state.activityState = .paused
        rearmThresholds()

        if state.stage != oldStage {
            return [.stageChanged(from: oldStage, to: state.stage)]
        }
        return []
    }

    /// Applies segmented diminishing returns above 100%:
    /// - 0%–100%: 1:1
    /// - Band k >= 1 (`100 + 10*(k-1)` to `100 + 10*k`): multiplier `1 / 4^k`.
    public static func applyDiminishingGain(from current: Double, rawGain: Double) -> Double {
        guard rawGain > 0 else { return max(0.0, current) }
        var vitality = max(0.0, current)
        var remaining = rawGain

        if vitality < 100.0 {
            let needed = 100.0 - vitality
            let used = min(remaining, needed)
            vitality += used
            remaining -= used
        }

        while remaining > 1e-12 {
            let bandIndex = Int(floor((vitality - 100.0) / 10.0)) + 1
            let bandTop = 100.0 + Double(bandIndex) * 10.0
            let multiplier = pow(0.25, Double(bandIndex))
            let spaceInBand = bandTop - vitality
            if spaceInBand <= 1e-12 {
                vitality = bandTop
                continue
            }
            let rawNeededToFill = spaceInBand / multiplier
            if remaining >= rawNeededToFill {
                vitality = bandTop
                remaining -= rawNeededToFill
            } else {
                vitality += remaining * multiplier
                remaining = 0
            }
        }
        return vitality
    }

    /// Apply a squat (or other exercise) check-in with segmented diminishing returns above 100%.
    @discardableResult
    public mutating func checkIn(_ exercise: Exercise = .squat, count: Int) -> CheckInResult {
        let rawGain = Double(max(0, count)) * exercise.vitalityPerRep
        let newVitality = Self.applyDiminishingGain(from: state.vitality, rawGain: rawGain)
        let actualGain = newVitality - state.vitality
        state.vitality = newVitality
        state.sittingSeconds = 0
        state.idleSeconds = 0
        state.gracePeriodHitZero = false
        state.timeSinceGraceHitZero = 0
        rearmThresholds()
        return CheckInResult(
            exercise: exercise,
            count: count,
            actualVitalityGain: actualGain,
            newVitality: state.vitality
        )
    }

    /// Preview the actual vitality gain for a check-in without mutating state.
    public func previewGain(_ exercise: Exercise = .squat, count: Int) -> Double {
        let rawGain = Double(max(0, count)) * exercise.vitalityPerRep
        return Self.applyDiminishingGain(from: state.vitality, rawGain: rawGain) - state.vitality
    }

    private mutating func evaluateTransitions(oldStage: VitalityStage) -> [EngineEvent] {
        var events: [EngineEvent] = []
        let rv = state.roundedVitality

        // Re-arm thresholds if vitality rose above them.
        rearmThresholds()

        // Fire newly crossed thresholds from highest to lowest.
        for threshold in EngineState.thresholds {
            if state.armedThresholds.contains(threshold) && rv <= Double(threshold) {
                state.armedThresholds.remove(threshold)
                events.append(.crossedThreshold(threshold))
                if threshold == 0 {
                    events.append(.hitZero)
                    if state.activityState == .counting {
                        state.gracePeriodHitZero = true
                        state.timeSinceGraceHitZero = 0
                    }
                }
            }
        }

        let newStage = state.stage
        if newStage != oldStage {
            events.append(.stageChanged(from: oldStage, to: newStage))
        }

        return events
    }

    private mutating func rearmThresholds() {
        let rv = state.roundedVitality
        for threshold in EngineState.thresholds where rv > Double(threshold) {
            state.armedThresholds.insert(threshold)
        }
    }
}
