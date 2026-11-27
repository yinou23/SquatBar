import Foundation
import AppKit

final class SystemEventMonitor {
    private var workspaceObservers: [NSObjectProtocol] = []
    private var distributedObservers: [NSObjectProtocol] = []
    private var defaultObservers: [NSObjectProtocol] = []

    init(
        onAway: @escaping () -> Void,
        onReturn: @escaping () -> Void,
        onTerminate: @escaping () -> Void
    ) {
        let wsCenter = NSWorkspace.shared.notificationCenter
        let distCenter = DistributedNotificationCenter.default()
        let appCenter = NotificationCenter.default

        let awayNames: [Notification.Name] = [
            NSWorkspace.willSleepNotification,
            NSWorkspace.sessionDidResignActiveNotification
        ]
        for name in awayNames {
            workspaceObservers.append(
                wsCenter.addObserver(forName: name, object: nil, queue: .main) { _ in onAway() }
            )
        }

        let returnNames: [Notification.Name] = [
            NSWorkspace.didWakeNotification,
            NSWorkspace.sessionDidBecomeActiveNotification
        ]
        for name in returnNames {
            workspaceObservers.append(
                wsCenter.addObserver(forName: name, object: nil, queue: .main) { _ in onReturn() }
            )
        }

        distributedObservers.append(
            distCenter.addObserver(
                forName: Notification.Name("com.apple.screenIsLocked"),
                object: nil,
                queue: .main
            ) { _ in onAway() }
        )

        distributedObservers.append(
            distCenter.addObserver(
                forName: Notification.Name("com.apple.screenIsUnlocked"),
                object: nil,
                queue: .main
            ) { _ in onReturn() }
        )

        defaultObservers.append(
            appCenter.addObserver(
                forName: NSApplication.willTerminateNotification,
                object: nil,
                queue: .main
            ) { _ in onTerminate() }
        )
    }

    deinit {
        let wsCenter = NSWorkspace.shared.notificationCenter
        workspaceObservers.forEach { wsCenter.removeObserver($0) }

        let distCenter = DistributedNotificationCenter.default()
        distributedObservers.forEach { distCenter.removeObserver($0) }

        let appCenter = NotificationCenter.default
        defaultObservers.forEach { appCenter.removeObserver($0) }
    }
}
