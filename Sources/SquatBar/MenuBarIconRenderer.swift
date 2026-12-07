import AppKit
import SquatBarCore

enum MenuBarIconRenderer {
    static let beatDuration: TimeInterval = 0.48

    /// Cycle length (beat + flat rest) by vitality stage.
    /// Returns `nil` when dead (heartbeat stops).
    static func cycleDuration(for stage: VitalityStage) -> TimeInterval? {
        switch stage {
        case .energetic, .worried:
            return 2.0
        case .squatTime:
            return 1.3
        case .critical:
            return 0.9
        case .dead:
            return nil
        }
    }

    /// Asymmetric "Lub-Dub" double-beat amplitude in `[0, 1]` for a given elapsed time inside a cycle:
    /// - `0.00–0.08s`: quick rise to 100% peak (Lub)
    /// - `0.08–0.16s`: quick dip to 10%
    /// - `0.16–0.26s`: secondary rise to 60% peak (Dub)
    /// - `0.26–0.44s`: smooth return to baseline
    /// - `> 0.44s`: completely flat rest (`0.0`)
    static func beatAmplitude(elapsedInCycle t: TimeInterval) -> CGFloat {
        guard t >= 0 && t < beatDuration else { return 0.0 }
        if t < 0.08 {
            return CGFloat(t / 0.08)
        } else if t < 0.16 {
            let p = (t - 0.08) / 0.08
            return CGFloat(1.0 - 0.9 * p)
        } else if t < 0.26 {
            let p = (t - 0.16) / 0.10
            return CGFloat(0.1 + 0.5 * p)
        } else if t < 0.44 {
            let p = (t - 0.26) / 0.18
            return CGFloat(0.6 * (1.0 - p))
        } else {
            return 0.0
        }
    }

    /// Smooth sinusoidal breathing alpha in `[0.35, 1.0]` over a 2-second cycle.
    static func breathingAlpha(at time: TimeInterval) -> CGFloat {
        let phase = (time / 2.0).truncatingRemainder(dividingBy: 1.0)
        let wave = 0.5 + 0.5 * sin(2.0 * .pi * phase)
        return CGFloat(0.35 + 0.65 * wave)
    }

    /// Renders a 23x18pt menu bar icon with:
    /// - Main ECG heartbeat scaled to ~82% and shifted bottom-left for breathing room
    /// - Enlarged 5pt circular top-right status dot (or `||` when paused, `+` when recovering)
    /// - Static red icon when dead (`0%`)
    static func render(
        stage: VitalityStage,
        activityState: ActivityState = .counting,
        amplitude: CGFloat = 0.0,
        dotAlpha: CGFloat = 1.0,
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
                dotAlpha: isDead ? 1.0 : dotAlpha,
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
        path.lineWidth = 1.5
        path.lineCapStyle = .round
        path.lineJoinStyle = .round

        // Scaled down (~82%) and shifted ~1.2pt toward bottom-left for clean top-right dot clearance
        let baseline: CGFloat = 12.2
        let startX: CGFloat = 1.0
        let endX: CGFloat = 14.8
        let cx: CGFloat = 7.9

        if isDead || amplitude <= 0.005 {
            path.move(to: NSPoint(x: startX, y: baseline))
            path.line(to: NSPoint(x: endX, y: baseline))
            path.stroke()
            return
        }

        let maxUp: CGFloat = 4.9
        let maxDown: CGFloat = 2.8
        let peakUp = maxUp * amplitude
        let peakDown = maxDown * amplitude

        path.move(to: NSPoint(x: startX, y: baseline))
        path.line(to: NSPoint(x: cx - 3.6, y: baseline))
        path.line(to: NSPoint(x: cx - 1.8, y: baseline - peakUp))
        path.line(to: NSPoint(x: cx, y: baseline + peakDown))
        path.line(to: NSPoint(x: cx + 1.8, y: baseline - peakUp * 0.45))
        path.line(to: NSPoint(x: cx + 3.6, y: baseline))
        path.line(to: NSPoint(x: endX, y: baseline))
        path.stroke()
    }

    private static func drawPhaseIndicator(
        stage: VitalityStage,
        activityState: ActivityState,
        dotAlpha: CGFloat,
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

        baseColor.withAlphaComponent(dotAlpha).setFill()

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
            // Enlarged 5.0pt circular dot in top-right with smooth breathing alpha
            let dotRect = NSRect(x: 17.0, y: 1.5, width: 5.0, height: 5.0)
            NSBezierPath(ovalIn: dotRect).fill()
        }
    }
}
