import AppKit
import SquatBarCore

enum MenuBarIconRenderer {
    /// Renders a crisp 23x18pt vector ECG pulse centered in the icon with an upper-right
    /// status indicator colored by current health level:
    /// - Active: filled dot
    /// - Paused / Away: pause bars (||)
    /// - Recovering: plus sign (+)
    static func render(
        stage: VitalityStage,
        activityState: ActivityState = .counting,
        animFrame: Int,
        showNudge: Bool
    ) -> NSImage {
        let size = NSSize(width: 23, height: 18)

        let image = NSImage(size: size, flipped: true) { _ in
            NSColor.labelColor.setStroke()
            drawCenteredPulse(stage: stage, frame: animFrame)
            drawPhaseIndicator(stage: stage, activityState: activityState, frame: animFrame, showNudge: showNudge)
            return true
        }

        // Non-template so the upper-right indicator renders in color while labelColor adapts automatically.
        image.isTemplate = false
        return image
    }

    private static func drawCenteredPulse(stage: VitalityStage, frame: Int) {
        let path = NSBezierPath()
        path.lineWidth = 1.6
        path.lineCapStyle = .round
        path.lineJoinStyle = .round

        let baseline: CGFloat = 11.0
        let startX: CGFloat = 1.5
        let endX: CGFloat = 17.5
        let cx: CGFloat = 9.5

        if stage == .dead {
            // Flatline at 0%
            path.move(to: NSPoint(x: startX, y: baseline))
            path.line(to: NSPoint(x: endX, y: baseline))
            path.stroke()
            return
        }

        // Beat envelope in place across 4 frames: rest -> peak -> rebound -> settle
        let scales: [CGFloat] = [0.25, 1.0, 0.55, 0.2]
        let scale = scales[frame % scales.count]

        let maxUp: CGFloat = 6.0
        let maxDown: CGFloat = 3.5
        let peakUp = maxUp * scale
        let peakDown = maxDown * scale

        path.move(to: NSPoint(x: startX, y: baseline))
        path.line(to: NSPoint(x: cx - 4.0, y: baseline))
        path.line(to: NSPoint(x: cx - 2.0, y: baseline - peakUp))
        path.line(to: NSPoint(x: cx, y: baseline + peakDown))
        path.line(to: NSPoint(x: cx + 2.0, y: baseline - peakUp * 0.45))
        path.line(to: NSPoint(x: cx + 4.0, y: baseline))
        path.line(to: NSPoint(x: endX, y: baseline))
        path.stroke()
    }

    private static func drawPhaseIndicator(
        stage: VitalityStage,
        activityState: ActivityState,
        frame: Int,
        showNudge: Bool
    ) {
        let color: NSColor
        switch stage {
        case .energetic:
            color = showNudge ? .systemOrange : .systemGreen
        case .worried:
            color = .systemYellow
        case .squatTime:
            color = .systemOrange
        case .critical:
            color = .systemRed
        case .dead:
            color = (frame % 2 == 0) ? .systemRed : NSColor.systemRed.withAlphaComponent(0.3)
        }

        color.setFill()

        switch activityState {
        case .paused, .away:
            // Crisp pause bars (||) in upper-right
            let barW: CGFloat = 1.5
            let barH: CGFloat = 5.0
            let topY: CGFloat = 1.5
            NSBezierPath(roundedRect: NSRect(x: 17.0, y: topY, width: barW, height: barH), xRadius: 0.5, yRadius: 0.5).fill()
            NSBezierPath(roundedRect: NSRect(x: 19.8, y: topY, width: barW, height: barH), xRadius: 0.5, yRadius: 0.5).fill()

        case .recovering:
            // Crisp plus sign (+) in upper-right
            let thickness: CGFloat = 1.5
            let length: CGFloat = 5.4
            let cx: CGFloat = 19.2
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
            // Slightly larger solid dot (4.8pt) in upper-right
            let dotRect = NSRect(x: 16.8, y: 1.6, width: 4.8, height: 4.8)
            NSBezierPath(ovalIn: dotRect).fill()
        }
    }
}
