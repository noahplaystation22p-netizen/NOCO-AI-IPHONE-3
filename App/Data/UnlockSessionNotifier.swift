import UserNotifications
import Foundation

enum UnlockSessionNotifier {
    private static let warningIdPrefix = "timepay.warning."
    private static let endCleanupId = "timepay.session.endCleanup"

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
        content.userInfo = ["timepay": "session-warning"]

        let interval = max(1, fire.timeIntervalSinceNow)
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: interval, repeats: false)
        let id = warningIdPrefix + UUID().uuidString
        let request = UNNotificationRequest(identifier: id, content: content, trigger: trigger)
        UNUserNotificationCenter.current().add(request)
    }

    /// Fires at session end so the app can clear the Live Activity if still reachable.
    static func scheduleSessionEndCleanup(at endDate: Date) {
        cancelSessionEndCleanup()
        let interval = max(1, endDate.timeIntervalSinceNow + 0.3)
        let content = UNMutableNotificationContent()
        content.title = "TIMEPAY"
        content.body = "Zeit beendet"
        content.sound = .default
        content.userInfo = ["timepay": "session-end"]
        content.interruptionLevel = .timeSensitive
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: interval, repeats: false)
        let request = UNNotificationRequest(identifier: endCleanupId, content: content, trigger: trigger)
        UNUserNotificationCenter.current().add(request)
    }

    static func cancelSessionEndCleanup() {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [endCleanupId])
        UNUserNotificationCenter.current().removeDeliveredNotifications(withIdentifiers: [endCleanupId])
    }

    static func cancelPending() {
        UNUserNotificationCenter.current().getPendingNotificationRequests { reqs in
            let ids = reqs.map(\.identifier).filter { $0.hasPrefix(warningIdPrefix) }
            UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: ids)
        }
    }
}
