import AppKit
import SwiftUI

/// Displays a non-focus-stealing floating banner in the top-right corner of the active screen.
@MainActor
final class BannerPresenter {
    private var panel: NSPanel?
    private var dismissWorkItem: DispatchWorkItem?

    func show(title: String, message: String, accent: Color = .orange, duration: TimeInterval = 6.0) {
        dismiss()

        let bannerView = BannerCardView(
            title: title,
            message: message,
            accent: accent,
            onDismiss: { [weak self] in self?.dismiss() }
        )

        let hosting = NSHostingController(rootView: bannerView)
        let size = NSSize(width: 280, height: 66)
        hosting.view.frame = NSRect(origin: .zero, size: size)

        let panel = NSPanel(
            contentRect: NSRect(origin: .zero, size: size),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.level = .floating
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]
        panel.ignoresMouseEvents = false
        panel.contentViewController = hosting

        if let screen = NSScreen.main ?? NSScreen.screens.first {
            let visible = screen.visibleFrame
            let origin = NSPoint(
                x: visible.maxX - size.width - 14,
                y: visible.maxY - size.height - 12
            )
            panel.setFrameOrigin(origin)
        }

        panel.alphaValue = 0
        panel.orderFrontRegardless()

        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = 0.2
            panel.animator().alphaValue = 1
        }

        self.panel = panel

        let work = DispatchWorkItem { [weak self] in
            Task { @MainActor in self?.dismiss() }
        }
        dismissWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + duration, execute: work)
    }

    func dismiss() {
        dismissWorkItem?.cancel()
        dismissWorkItem = nil
        guard let current = panel else { return }
        panel = nil
        NSAnimationContext.runAnimationGroup({ ctx in
            ctx.duration = 0.2
            current.animator().alphaValue = 0
        }, completionHandler: {
            current.orderOut(nil)
        })
    }
}

private struct BannerCardView: View {
    let title: String
    let message: String
    let accent: Color
    let onDismiss: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            Circle()
                .fill(accent)
                .frame(width: 8, height: 8)

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.subheadline.bold())
                    .lineLimit(1)
                Text(message)
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .lineLimit(2)
            }

            Spacer(minLength: 0)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .frame(width: 280, height: 66)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.1), lineWidth: 0.5)
        )
        .contentShape(Rectangle())
        .onTapGesture {
            onDismiss()
        }
    }
}
