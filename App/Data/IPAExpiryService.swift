import Foundation
import UserNotifications

/// Reads the real signing / provisioning expiry when available (embedded.mobileprovision).
/// Never invents a fake 7-day clock for unsigned builds.
@MainActor
enum IPAExpiryService {
    private static let lastNotifiedDayKey = "timepay.ipa.expiry.lastNotifiedDay"
    private static let scheduledIds = ["timepay.ipa.expiry.2d", "timepay.ipa.expiry.1d"]

    struct Status: Equatable {
        var expirationDate: Date
        var daysRemaining: Int
        var sourceLabel: String

        var line: String {
            if daysRemaining <= 0 {
                return "IPA abgelaufen (oder heute)"
            }
            if daysRemaining == 1 {
                return "IPA läuft ab in 1 Tag"
            }
            return "IPA läuft ab in \(daysRemaining) Tagen"
        }
    }

    static func status(now: Date = Date()) -> Status? {
        guard let expiration = provisioningExpirationDate() else { return nil }
        let cal = Calendar.current
        let start = cal.startOfDay(for: now)
        let end = cal.startOfDay(for: expiration)
        let days = max(0, cal.dateComponents([.day], from: start, to: end).day ?? 0)
        return Status(
            expirationDate: expiration,
            daysRemaining: days,
            sourceLabel: "Laut Provisioning-Profil"
        )
    }

    /// Schedule 2-day and 1-day reminders; replaces prior IPA expiry notifications.
    static func rescheduleReminders(now: Date = Date()) {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: scheduledIds)
        center.removeDeliveredNotifications(withIdentifiers: scheduledIds)

        guard let status = status(now: now), status.daysRemaining > 0 else { return }
        requestPermissionIfNeeded()

        func schedule(id: String, daysBefore: Int, body: String) {
            let fireDay = Calendar.current.date(
                byAdding: .day,
                value: -daysBefore,
                to: Calendar.current.startOfDay(for: status.expirationDate)
            )
            guard let fireDay else { return }
            var comps = Calendar.current.dateComponents([.year, .month, .day], from: fireDay)
            comps.hour = 10
            comps.minute = 0
            let fire = Calendar.current.date(from: comps) ?? fireDay
            guard fire > now else { return }

            let content = UNMutableNotificationContent()
            content.title = "TIMEPAY IPA"
            content.body = body
            content.sound = .default
            content.userInfo = ["timepay": "ipa-expiry"]
            let trigger = UNCalendarNotificationTrigger(
                dateMatching: Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: fire),
                repeats: false
            )
            center.add(UNNotificationRequest(identifier: id, content: content, trigger: trigger))
        }

        schedule(
            id: scheduledIds[0],
            daysBefore: 2,
            body: "Deine Sideload-IPA läuft in 2 Tagen ab. Bald neu signieren."
        )
        schedule(
            id: scheduledIds[1],
            daysBefore: 1,
            body: "Deine Sideload-IPA läuft morgen ab. Bitte neu installieren/signieren."
        )
    }

    private static func requestPermissionIfNeeded() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { _, _ in }
    }

    /// Parse ExpirationDate from embedded.mobileprovision (DER + plist).
    private static func provisioningExpirationDate() -> Date? {
        guard let url = Bundle.main.url(forResource: "embedded", withExtension: "mobileprovision"),
              let data = try? Data(contentsOf: url),
              let plist = extractPlist(from: data),
              let exp = plist["ExpirationDate"] as? Date
        else { return nil }
        return exp
    }

    private static func extractPlist(from data: Data) -> [String: Any]? {
        // Provisioning profiles are CMS/DER wrapped; the XML plist sits between known markers.
        guard let asString = String(data: data, encoding: .isoLatin1) else { return nil }
        guard let start = asString.range(of: "<?xml"),
              let end = asString.range(of: "</plist>") else { return nil }
        let xml = String(asString[start.lowerBound..<end.upperBound])
        guard let xmlData = xml.data(using: .utf8) else { return nil }
        return (try? PropertyListSerialization.propertyList(from: xmlData, options: [], format: nil)) as? [String: Any]
    }
}
