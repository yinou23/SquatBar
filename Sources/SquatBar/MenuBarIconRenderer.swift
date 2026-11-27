import AppKit
import SquatBarCore

enum MenuBarIconRenderer {
    /// Renders a crisp 22x18pt vector ECG pulse centered in the icon with a small upper-right phase dot.
    /// Pulses in place (slower when healthy, faster as vitality drops), flatlines at 0%.
    static func render(
        stage: VitalityStage,
        animFrame: Int,
        showNudge: Bool
    ) -> NSImage {
        let size = NSSize(width: 22, height: 18)

        let image = NSImage(size: size, flipped: true) { _ in
            NSColor.labelColor.setStroke()
            drawCenteredPulse(stage: stage, frame: animFrame)
            drawPhaseDot(stage: stage, frame: animFrame, showNudge: showNudge)
            return true
        }

        // Non-template so the upper-right phase dot renders in color while labelColor adapts automatically.
        image.isTemplate = false
        return image
    }

    private static func drawCenteredPulse(stage: VitalityStage, frame: Int) {
        let path = NSBezierPath()
        path.lineWidth = 1.6
        path.lineCapStyle = .round
        path.lineJoinStyle = .round

        let baseline: CGFloat = 10.5
        let startX: CGFloat = 2.0
        let endX: CGFloat = 18.0
        let cx: CGFloat = 10.0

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

        let maxUp: CGFloat = 6.2
        let maxDown: CGFloat = 3.6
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

    private static func drawPhaseDot(stage: VitalityStage, frame: Int, showNudge: Bool) {
        let dotColor: NSColor
        switch stage {
        case .energetic:
            dotColor = showNudge ? .systemOrange : .systemGreen
        case .worried:
            dotColor = .systemYellow
        case .squatTime:
            dotColor = .systemOrange
        case .critical:
            dotColor = .systemRed
        case .dead:
            dotColor = (frame % 2 == 0) ? .systemRed : NSColor.systemRed.withAlphaComponent(0.3)
        }

        dotColor.setFill()
        let dotRect = NSRect(x: 17.5, y: 2.0, width: 3.5, height: 3.5)
        NSBezierPath(ovalIn: dotRect).fill()
    }
}
