import UserNotifications

/// Handles session-end notification so Live Activity can dismiss without a manual tap into the UI.
final class TimepayNotificationDelegate: NSObject, UNUserNotificationCenterDelegate {
    static let shared = TimepayNotificationDelegate()

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        if notification.request.content.userInfo["timepay"] as? String == "session-end" {
            await MainActor.run {
                Task { await UnlockLiveActivityController.shared.endIfExpired(showFinished: true) }
            }
            return [.banner, .sound]
        }
        return [.banner, .sound]
    }

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse
    ) async {
        if response.notification.request.content.userInfo["timepay"] as? String == "session-end" {
            await MainActor.run {
                Task { await UnlockLiveActivityController.shared.endIfExpired(showFinished: true) }
            }
        }
    }
}
