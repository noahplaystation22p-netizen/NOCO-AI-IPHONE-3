import UserNotifications
import SwiftData

/// Handles session-end + quest taps. Avoids capturing SwiftData contexts across UN callbacks.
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
        let info = response.notification.request.content.userInfo
        let kind = info["timepay"] as? String
        let identifier = response.notification.request.identifier

        await MainActor.run {
            if kind == "session-end" {
                Task { await UnlockLiveActivityController.shared.endIfExpired(showFinished: true) }
                return
            }

            // Quest reminders (and any quest-prefixed id) → Quests tab, never touch ModelContext here.
            if kind == "quest" || identifier.hasPrefix("timepay.quest.") {
                PaymentRouter.shared.requestQuestsTab()
                return
            }

            if kind == "zeitvertrag" || identifier.hasPrefix("timepay.zeitvertrag.") {
                PaymentRouter.shared.requestZeitvertrag()
                return
            }

            if kind == "lifegarden" || identifier.hasPrefix("timepay.lifegarden.") {
                PaymentRouter.shared.requestLifeGarden()
                return
            }

            if kind == "smart-alert" || identifier.hasPrefix("timepay.smartAlert.") {
                // Open home so the user sees balance / daily limit at a glance.
                PaymentRouter.shared.requestHomeTab()
            }
        }
    }
}
