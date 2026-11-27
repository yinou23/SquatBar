import Foundation
import CoreGraphics
import IOKit.pwr_mgt
import SquatBarCore

protocol ActivitySensing {
    func sample(isAway: Bool) -> ActivitySample
}

struct SystemActivitySensor: ActivitySensing {
    /// Keep-awake utilities whose display-sleep assertions should NOT count as watching video.
    private static let excludedProcesses: Set<String> = [
        "amphetamine",
        "caffeine",
        "caffeinate",
        "keepingyouawake",
        "lungo",
        "theine",
        "owly"
    ]

    func sample(isAway: Bool) -> ActivitySample {
        if isAway {
            return ActivitySample(secondsSinceInput: .infinity, hasDisplayAssertion: false, isAway: true)
        }
        return ActivitySample(
            secondsSinceInput: secondsSinceLastPeripheralInput(),
            hasDisplayAssertion: hasActiveDisplaySleepAssertion(),
            isAway: false
        )
    }

    private func secondsSinceLastPeripheralInput() -> TimeInterval {
        if let anyInput = CGEventType(rawValue: UInt32.max) {
            let secs = CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: anyInput)
            if secs.isFinite && secs >= 0 {
                return secs
            }
        }
        let types: [CGEventType] = [.mouseMoved, .keyDown, .leftMouseDown, .rightMouseDown, .scrollWheel]
        let times = types.map {
            CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: $0)
        }.filter { $0.isFinite && $0 >= 0 }
        return times.min() ?? .infinity
    }

    private func hasActiveDisplaySleepAssertion() -> Bool {
        var assertionsRef: Unmanaged<CFDictionary>?
        let status = IOPMCopyAssertionsByProcess(&assertionsRef)
        guard status == kIOReturnSuccess,
              let byProcess = assertionsRef?.takeRetainedValue() as? [NSNumber: [[String: Any]]] else {
            return false
        }

        let targetTypes: Set<String> = [
            kIOPMAssertionTypePreventUserIdleDisplaySleep as String,
            "PreventUserIdleDisplaySleep",
            "NoDisplaySleepAssertion"
        ]

        for (_, assertions) in byProcess {
            for assertion in assertions {
                guard let assertType = assertion[kIOPMAssertionTypeKey as String] as? String,
                      targetTypes.contains(assertType) else {
                    continue
                }
                let processName = (assertion["Process Name"] as? String ?? "").lowercased()
                if Self.excludedProcesses.contains(processName) {
                    continue
                }
                return true
            }
        }
        return false
    }
}
