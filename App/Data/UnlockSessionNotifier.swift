import UserNotifications
import Foundation

enum UnlockSessionNotifier {
    private static let warningIdPrefix = "timepay.warning."

    static func requestPermissionIfNeeded() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { _, _ in }
    }

    /// Schedules a local notification 30s before session end.
    static func scheduleThirtySecondWarning(minutes: Int, endDate: Date) {
        let fire = endDate.addingTimeInterval(-30)
        guard fire > Date().addingTimeInterval(2) else { return }

        cancelPending()

        let content = UNMutableNotificationContent()
        content.title = "TIMEPAY"
        content.body = "Nur noch 30 Sekunden — deine Zeit läuft bald ab."
        content.sound = .default

        let interval = max(1, fire.timeIntervalSinceNow)
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: interval, repeats: false)
        let id = warningIdPrefix + UUID().uuidString
        let request = UNNotificationRequest(identifier: id, content: content, trigger: trigger)
        UNUserNotificationCenter.current().add(request)
    }

    static func cancelPending() {
        UNUserNotificationCenter.current().getPendingNotificationRequests { reqs in
            let ids = reqs.map(\.identifier).filter { $0.hasPrefix(warningIdPrefix) }
            UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: ids)
        }
    }
}
