import Foundation
import UserNotifications
import NotchMonitorCore

/// Delivers local macOS threshold notifications when running inside a bundled `.app` (F-1.5).
/// Safely no-ops when executed as a bare SwiftPM binary without a bundle identifier.
@MainActor
final class LocalAlertNotifier: NSObject, UNUserNotificationCenterDelegate {
    private let isAvailable: Bool

    override init() {
        self.isAvailable = Bundle.main.bundleIdentifier != nil
        super.init()
        guard isAvailable else {
            return
        }
        let center = UNUserNotificationCenter.current()
        center.delegate = self
        center.requestAuthorization(options: [.alert, .sound]) { _, _ in }
    }

    func deliver(_ events: [AlertEvent]) {
        guard isAvailable, !events.isEmpty else {
            return
        }

        let center = UNUserNotificationCenter.current()
        for event in events {
            let content = UNMutableNotificationContent()
            content.title = event.title
            content.body = event.message
            content.sound = .default

            let request = UNNotificationRequest(
                identifier: "notch-monitor-\(event.kind.rawValue)-\(Int(event.timestamp.timeIntervalSince1970))",
                content: content,
                trigger: nil
            )
            center.add(request)
        }
    }

    func deliverNotice(_ notice: StatusNotice) {
        guard isAvailable else {
            return
        }

        let content = UNMutableNotificationContent()
        content.title = notice.title
        content.body = notice.message
        content.sound = .default

        let request = UNNotificationRequest(
            identifier: "notch-monitor-notice-\(Int(Date().timeIntervalSince1970))",
            content: content,
            trigger: nil
        )
        UNUserNotificationCenter.current().add(request)
    }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .sound])
    }
}
