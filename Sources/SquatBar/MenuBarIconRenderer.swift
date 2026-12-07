import AppKit
import SquatBarCore

enum MenuBarIconRenderer {
    static let beatDuration: TimeInterval = 0.45

    /// Single-beat cycle length (beat + long flat rest) by vitality stage.
    /// Returns `nil` when dead (heartbeat stops).
    static func cycleDuration(for stage: VitalityStage) -> TimeInterval? {
        switch stage {
        case .energetic:
            return 4.0
        case .worried:
            return 3.0
        case .squatTime:
            return 2.0
        case .critical:
            return 1.2
        case .dead:
            return nil
        }
    }

    /// Single-beat pulse envelope in `[0, 1]` for elapsed time inside a cycle:
    /// - `0.00–0.14s`: quick rise to 100% peak
    /// - `0.14–0.42s`: smooth fall back to baseline
    /// - `> 0.42s`: completely flat rest (`0.0`)
    static func beatAmplitude(elapsedInCycle t: TimeInterval) -> CGFloat {
        guard t >= 0 && t < beatDuration else { return 0.0 }
        if t < 0.14 {
            return CGFloat(t / 0.14)
        } else if t < 0.42 {
            let p = (t - 0.14) / 0.28
            return CGFloat(1.0 - p)
        } else {
            return 0.0
        }
    }

    /// Discrete on/off blink state for the top-right dot:
    /// - Green (`>50%`): blinks once every 4.0s
    /// - Yellow / Orange (`<=50%`, `<=40%`): blinks once every 2.0s
    /// - Red (`<=20%`): blinks once every 1.0s
    /// - Dead (`0%`): solid static red (always on, no blink)
    static func isDotVisible(for stage: VitalityStage, at time: TimeInterval) -> Bool {
        switch stage {
        case .energetic:
            let phase = time.truncatingRemainder(dividingBy: 4.0)
            return phase < 3.5
        case .worried, .squatTime:
            let phase = time.truncatingRemainder(dividingBy: 2.0)
            return phase < 1.6
        case .critical:
            let phase = time.truncatingRemainder(dividingBy: 1.0)
            return phase < 0.65
        case .dead:
            return true
        }
    }

    /// Renders a 23x18pt menu bar icon with:
    /// - High-visibility single-beat ECG pulse shifted bottom-left for clean top-right dot clearance
    /// - Enlarged 5pt circular top-right status dot (or `||` when paused, `+` when recovering)
    /// - Static red icon when dead (`0%`)
    static func render(
        stage: VitalityStage,
        activityState: ActivityState = .counting,
        amplitude: CGFloat = 0.0,
        dotVisible: Bool = true,
        showNudge: Bool = false
    ) -> NSImage {
        let size = NSSize(width: 23, height: 18)
        let isDead = (stage == .dead)

        let image = NSImage(size: size, flipped: true) { _ in
            // Main ECG pulse: static red when dead, monochrome adapting to menu bar otherwise
            (isDead ? NSColor.systemRed : NSColor.labelColor).setStroke()
            drawPulse(isDead: isDead, amplitude: amplitude)

            // Top-right indicator colored by health level
            drawPhaseIndicator(
                stage: stage,
                activityState: activityState,
                dotVisible: isDead ? true : dotVisible,
                showNudge: showNudge
            )
            return true
        }

        // Non-template so colored dot & dead red state render in full color while labelColor adapts.
        image.isTemplate = false
        return image
    }

    private static func drawPulse(isDead: Bool, amplitude: CGFloat) {
        let path = NSBezierPath()
        path.lineWidth = 1.65
        path.lineCapStyle = .round
        path.lineJoinStyle = .round

        // Shifted bottom-left with large vertical amplitude for clear visibility at 18pt
        let baseline: CGFloat = 12.0
        let startX: CGFloat = 1.0
        let endX: CGFloat = 15.2
        let cx: CGFloat = 8.1

        if isDead || amplitude <= 0.005 {
            path.move(to: NSPoint(x: startX, y: baseline))
            path.line(to: NSPoint(x: endX, y: baseline))
            path.stroke()
            return
        }

        let maxUp: CGFloat = 8.5
        let maxDown: CGFloat = 4.5
        let peakUp = maxUp * amplitude
        let peakDown = maxDown * amplitude

        path.move(to: NSPoint(x: startX, y: baseline))
        path.line(to: NSPoint(x: cx - 3.6, y: baseline))
        path.line(to: NSPoint(x: cx - 1.6, y: baseline - peakUp))
        path.line(to: NSPoint(x: cx + 0.4, y: baseline + peakDown))
        path.line(to: NSPoint(x: cx + 2.4, y: baseline))
        path.line(to: NSPoint(x: endX, y: baseline))
        path.stroke()
    }

    private static func drawPhaseIndicator(
        stage: VitalityStage,
        activityState: ActivityState,
        dotVisible: Bool,
        showNudge: Bool
    ) {
        let baseColor: NSColor
        switch stage {
        case .energetic:
            baseColor = showNudge ? .systemOrange : .systemGreen
        case .worried:
            baseColor = .systemYellow
        case .squatTime:
            baseColor = .systemOrange
        case .critical, .dead:
            baseColor = .systemRed
        }

        baseColor.setFill()

        switch activityState {
        case .paused, .away:
            let barW: CGFloat = 1.5
            let barH: CGFloat = 5.0
            let topY: CGFloat = 1.5
            NSBezierPath(roundedRect: NSRect(x: 17.2, y: topY, width: barW, height: barH), xRadius: 0.5, yRadius: 0.5).fill()
            NSBezierPath(roundedRect: NSRect(x: 20.0, y: topY, width: barW, height: barH), xRadius: 0.5, yRadius: 0.5).fill()

        case .recovering:
            let thickness: CGFloat = 1.5
            let length: CGFloat = 5.4
            let cx: CGFloat = 19.5
            let cy: CGFloat = 4.0
            NSBezierPath(
                roundedRect: NSRect(x: cx - length / 2, y: cy - thickness / 2, width: length, height: thickness),
                xRadius: 0.5, yRadius: 0.5
            ).fill()
            NSBezierPath(
                roundedRect: NSRect(x: cx - thickness / 2, y: cy - length / 2, width: thickness, height: length),
                xRadius: 0.5, yRadius: 0.5
            ).fill()

        case .counting, .countingVideo:
            guard dotVisible else { return }
            let dotRect = NSRect(x: 17.0, y: 1.5, width: 5.0, height: 5.0)
            NSBezierPath(ovalIn: dotRect).fill()
        }
    }
}
