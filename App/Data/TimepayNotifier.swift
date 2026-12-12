import Foundation
import UserNotifications

enum TimepayNotifier {
    private static let salaryId = "timepay.salary.due"

    static func requestPermissionIfNeeded() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { _, _ in }
    }

    /// Immediate local notice when salary was just credited.
    static func notifySalaryReceived(amount: Int, frequencyTitle: String) {
        requestPermissionIfNeeded()
        let content = UNMutableNotificationContent()
        content.title = "Gehalt eingegangen"
        content.body = "+\(amount) Min (\(frequencyTitle)) — dein TIMEPAY-Konto wurde aufgefüllt."
        content.sound = .default
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 1, repeats: false)
        let request = UNNotificationRequest(
            identifier: "timepay.salary.paid.\(UUID().uuidString)",
            content: content,
            trigger: trigger
        )
        UNUserNotificationCenter.current().add(request)
    }

    /// Schedule a reminder for the next salary period start (best-effort).
    static func scheduleNextSalaryReminder(frequency: SalaryFrequency, amount: Int) {
        requestPermissionIfNeeded()
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [salaryId])

        guard let fire = nextPeriodStart(for: frequency) else { return }
        let interval = fire.timeIntervalSinceNow
        guard interval > 60 else { return }

        let content = UNMutableNotificationContent()
        content.title = "Gehalt steht an"
        content.body = "Öffne TIMEPAY — \(amount) Min (\(frequency.title)) können gutgeschrieben werden."
        content.sound = .default

        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: interval, repeats: false)
        let request = UNNotificationRequest(identifier: salaryId, content: content, trigger: trigger)
        UNUserNotificationCenter.current().add(request)
    }

    static func cancelSalaryReminder() {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [salaryId])
    }

    private static func nextPeriodStart(for frequency: SalaryFrequency, from date: Date = Date()) -> Date? {
        let cal = Calendar.current
        switch frequency {
        case .daily:
            return cal.nextDate(after: date, matching: DateComponents(hour: 0, minute: 1), matchingPolicy: .nextTime)
        case .weekly:
            return cal.nextDate(
                after: date,
                matching: DateComponents(hour: 0, minute: 1, weekday: cal.firstWeekday),
                matchingPolicy: .nextTime
            )
        case .monthly:
            var comps = cal.dateComponents([.year, .month], from: date)
            comps.month = (comps.month ?? 1) + 1
            comps.day = 1
            comps.hour = 0
            comps.minute = 1
            return cal.date(from: comps)
        }
    }
}
