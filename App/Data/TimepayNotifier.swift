import Foundation
import UserNotifications

enum TimepayNotifier {
    private static let salaryId = "timepay.salary.due"
    private static let coolingId = "timepay.cooling.ready"
    private static let schedulePrefix = "timepay.schedule."
    private static let guardEndId = "timepay.globalguard.end"

    static func requestPermissionIfNeeded() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { _, _ in }
    }

    static func scheduleCoolingReady(at date: Date, amount: Int) {
        requestPermissionIfNeeded()
        cancelCoolingReady()
        let interval = date.timeIntervalSinceNow
        guard interval > 1 else { return }
        let content = UNMutableNotificationContent()
        content.title = "Cooling Period vorbei"
        content.body = "\(amount) Min bereit — öffne TIMEPAY und tippe „Jetzt bezahlen“."
        content.sound = .default
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: interval, repeats: false)
        UNUserNotificationCenter.current().add(
            UNNotificationRequest(identifier: coolingId, content: content, trigger: trigger)
        )
    }

    static func cancelCoolingReady() {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [coolingId])
    }

    static func scheduleFreezeWindowNotifications(title: String, start: Date, end: Date) {
        requestPermissionIfNeeded()
        let startId = schedulePrefix + "start." + title
        let endId = schedulePrefix + "end." + title
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [startId, endId])

        func add(id: String, fire: Date, body: String, notifTitle: String) {
            let interval = fire.timeIntervalSinceNow
            guard interval > 5 else { return }
            let content = UNMutableNotificationContent()
            content.title = notifTitle
            content.body = body
            content.sound = .default
            let trigger = UNTimeIntervalNotificationTrigger(timeInterval: interval, repeats: false)
            UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: id, content: content, trigger: trigger))
        }

        add(id: startId, fire: start, body: "„\(title)“ — Auszahlungen sind jetzt gesperrt.", notifTitle: "Zeitplan gestartet")
        add(id: endId, fire: end, body: "„\(title)“ ist vorbei — Auszahlungen wieder möglich.", notifTitle: "Zeitplan beendet")
    }

    static func scheduleGlobalGuardEnd(at date: Date) {
        requestPermissionIfNeeded()
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [guardEndId])
        let interval = date.timeIntervalSinceNow
        guard interval > 5 else { return }
        let content = UNMutableNotificationContent()
        content.title = "Änderungsschutz beendet"
        content.body = "Zahlungseinstellungen können wieder geändert werden."
        content.sound = .default
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: interval, repeats: false)
        UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: guardEndId, content: content, trigger: trigger))
    }

    static func schedulePreBookingAvailable(at date: Date, minutes: Int, bookingId: UUID) {
        requestPermissionIfNeeded()
        let id = "timepay.prebook.\(bookingId.uuidString)"
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [id])
        let interval = date.timeIntervalSinceNow
        guard interval > 5 else { return }
        let content = UNMutableNotificationContent()
        content.title = "Vorbestellte Zeit verfügbar"
        content.body = "Deine vorbestellte Zeit (\(minutes) Min) ist jetzt verfügbar."
        content.sound = .default
        content.userInfo = ["timepay": "prebook", "id": bookingId.uuidString]
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: interval, repeats: false)
        UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: id, content: content, trigger: trigger))
    }

    static func notifyPreBookingExpired(minutes: Int) {
        requestPermissionIfNeeded()
        let content = UNMutableNotificationContent()
        content.title = "PRE-BOOKING verfallen"
        content.body = "\(minutes) Min wurden nicht eingelöst — keine Erstattung."
        content.sound = .default
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 1, repeats: false)
        UNUserNotificationCenter.current().add(
            UNNotificationRequest(identifier: "timepay.prebook.expired.\(UUID().uuidString)", content: content, trigger: trigger)
        )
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
