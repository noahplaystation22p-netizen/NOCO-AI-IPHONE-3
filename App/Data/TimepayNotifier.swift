import Foundation
import SwiftData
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

    /// Schedule a reminder for the next configured salary pay moment.
    @MainActor
    static func scheduleNextSalaryReminder(frequency: SalaryFrequency, amount: Int, settings: AppSettings) {
        requestPermissionIfNeeded()
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [salaryId])

        guard let fire = SalaryService.nextPayDate(from: Date(), frequency: frequency, settings: settings) else { return }
        let interval = fire.timeIntervalSinceNow
        guard interval > 60 else { return }

        let content = UNMutableNotificationContent()
        content.title = "Gehalt steht an"
        content.body = "Öffne TIMEPAY — \(amount) Min (\(frequency.title)) · \(SalaryService.scheduleSummary(frequency: frequency, settings: settings))."
        content.sound = .default

        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: interval, repeats: false)
        let request = UNNotificationRequest(identifier: salaryId, content: content, trigger: trigger)
        UNUserNotificationCenter.current().add(request)
    }

    static func cancelSalaryReminder() {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [salaryId])
    }

    // MARK: - Credit due

    private static let creditDueId = "timepay.credit.due"

    static func scheduleCreditDue(at date: Date, repay: Int) {
        requestPermissionIfNeeded()
        cancelCreditDue()
        let interval = date.timeIntervalSinceNow
        guard interval > 1 else { return }
        let content = UNMutableNotificationContent()
        content.title = "Kredit fällig"
        content.body = "Noch \(max(0, repay)) Min zurückzahlen — öffne TIMEPAY."
        content.sound = .default
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: interval, repeats: false)
        UNUserNotificationCenter.current().add(
            UNNotificationRequest(identifier: creditDueId, content: content, trigger: trigger)
        )
    }

    static func cancelCreditDue() {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [creditDueId])
    }

    // MARK: - Quest reminders

    private static let questReminderPrefix = "timepay.quest.reminder."

    /// Rebuild all quest reminder notifications from current goals.
    @MainActor
    static func rescheduleAllQuestReminders(in context: ModelContext) {
        requestPermissionIfNeeded()
        UNUserNotificationCenter.current().getPendingNotificationRequests { pending in
            let ids = pending.map(\.identifier).filter { $0.hasPrefix(questReminderPrefix) }
            UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: ids)
            Task { @MainActor in
                scheduleQuestRemindersNow(in: context)
            }
        }
    }

    @MainActor
    private static func scheduleQuestRemindersNow(in context: ModelContext) {
        let engine = QuestRewardEngine.shared
        let day = QuestDay.key(in: context)
        let groups = engine.activeGroups(in: context)
        let activeIds = Set(groups.map(\.id))
        let goals = ((try? context.fetch(FetchDescriptor<DailyGoal>())) ?? [])
            .filter { $0.isEnabled && activeIds.contains($0.groupId) && !$0.reminderMinutesOfDay.isEmpty }

        let cal = Calendar.current
        let now = Date()

        for goal in goals {
            let doneToday = engine.isGoalDone(goal.id, dayKey: day, in: context)
            for minutes in goal.reminderMinutesOfDay {
                let hour = minutes / 60
                let minute = minutes % 60
                var comps = DateComponents()
                comps.hour = hour
                comps.minute = minute
                guard var fire = cal.nextDate(
                    after: now.addingTimeInterval(-60),
                    matching: comps,
                    matchingPolicy: .nextTime
                ) else { continue }

                // If already done today and next fire is still today, push to tomorrow.
                if doneToday, cal.isDate(fire, inSameDayAs: now) {
                    fire = cal.date(byAdding: .day, value: 1, to: fire) ?? fire
                }

                let interval = fire.timeIntervalSinceNow
                guard interval > 15 else { continue }

                let id = "\(questReminderPrefix)\(goal.id.uuidString).\(minutes)"
                let content = UNMutableNotificationContent()
                content.title = "Quest-Erinnerung"
                content.body = "Zeit für „\(goal.title)“ — öffne TIMEPAY und hak ab."
                content.sound = .default
                content.userInfo = ["timepay": "quest", "goalId": goal.id.uuidString]

                // One-shot; reschedule on next app open / quest edit.
                let trigger = UNTimeIntervalNotificationTrigger(timeInterval: interval, repeats: false)
                UNUserNotificationCenter.current().add(
                    UNNotificationRequest(identifier: id, content: content, trigger: trigger)
                )
            }
        }
    }

    @MainActor
    static func cancelQuestReminders(for goalId: UUID) {
        let prefix = "\(questReminderPrefix)\(goalId.uuidString)."
        UNUserNotificationCenter.current().getPendingNotificationRequests { pending in
            let ids = pending.map(\.identifier).filter { $0.hasPrefix(prefix) }
            UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: ids)
        }
    }
}

