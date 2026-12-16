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

    /// Clears session / pay ephemerals from Notification Center on app open.
    /// Quest reminders stay until the user taps them.
    static func clearEphemeralDeliveredNotifications() {
        let center = UNUserNotificationCenter.current()
        center.getDeliveredNotifications { delivered in
            let remove = delivered.compactMap { note -> String? in
                let id = note.request.identifier
                let kind = note.request.content.userInfo["timepay"] as? String
                if kind == "quest" || id.hasPrefix("timepay.quest.") { return nil }
                if kind == "ipa-expiry" || id.hasPrefix("timepay.ipa.") { return nil }
                if kind == "lifegarden" || id.hasPrefix("timepay.lifegarden.") { return nil }
                if kind == "zeitvertrag" || id.hasPrefix("timepay.zeitvertrag.") { return nil }
                // Session warnings / end / cooling / salary nudges are ephemeral.
                if kind == "session-end"
                    || kind == "session-warning"
                    || kind == "smart-alert"
                    || id.hasPrefix("timepay.warning.")
                    || id.hasPrefix("timepay.smartAlert.")
                    || id == "timepay.session.endCleanup"
                    || id.hasPrefix("timepay.cooling.")
                    || id.hasPrefix("timepay.salary.")
                    || id.hasPrefix("timepay.schedule.") {
                    return id
                }
                // Default: clear unknown TIMEPAY pay/time alerts, keep quests.
                if id.hasPrefix("timepay."), kind == nil {
                    if id.contains("quest") { return nil }
                    return id
                }
                return nil
            }
            guard !remove.isEmpty else { return }
            center.removeDeliveredNotifications(withIdentifiers: remove)
        }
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

    static func notifyAutoDonate(minutes: Int) {
        requestPermissionIfNeeded()
        let content = UNMutableNotificationContent()
        content.title = "Tägliche Zeitspende"
        content.body = "Deine tägliche Zeitspende wurde durchgeführt. Du hast heute \(max(1, minutes)) Minuten für dich und dein echtes Leben zurückgewonnen."
        content.sound = .default
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 1, repeats: false)
        UNUserNotificationCenter.current().add(
            UNNotificationRequest(
                identifier: "timepay.autodonate.\(UUID().uuidString)",
                content: content,
                trigger: trigger
            )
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

    // MARK: - Credit reminders

    private static let creditWarnId = "timepay.credit.warn"
    private static let creditDueId = "timepay.credit.due"
    private static let creditOverdueId = "timepay.credit.overdue"

    static func scheduleCreditReminders(dueAt date: Date, repay: Int) {
        requestPermissionIfNeeded()
        cancelCreditReminders()
        let owed = max(0, repay)

        if let warnDate = Calendar.current.date(byAdding: .day, value: -1, to: date) {
            scheduleCreditNotification(
                id: creditWarnId,
                at: warnDate,
                title: "Kredit morgen fällig",
                body: "Bis morgen \(owed) Min zurückzahlen — früher tilgen spart Verzugszinsen."
            )
        }

        scheduleCreditNotification(
            id: creditDueId,
            at: date,
            title: "Kredit heute fällig",
            body: "Noch \(owed) Min offen — öffne TIMEPAY zum Tilgen."
        )
    }

    /// Legacy name used by older call sites.
    static func scheduleCreditDue(at date: Date, repay: Int) {
        scheduleCreditReminders(dueAt: date, repay: repay)
    }

    static func cancelCreditReminders() {
        UNUserNotificationCenter.current().removePendingNotificationRequests(
            withIdentifiers: [creditWarnId, creditDueId, creditOverdueId]
        )
    }

    static func cancelCreditDue() {
        cancelCreditReminders()
    }

    static func notifyCreditOverdue(repay: Int) {
        requestPermissionIfNeeded()
        let content = UNMutableNotificationContent()
        content.title = "Kredit überfällig"
        content.body = "Noch \(max(0, repay)) Min — täglich steigen Verzugszinsen. Nach \(CreditService.enforcementGraceDays) Tagen Zwangsvollstreckung."
        content.sound = .default
        UNUserNotificationCenter.current().add(
            UNNotificationRequest(identifier: creditOverdueId, content: content, trigger: nil)
        )
    }

    private static func scheduleCreditNotification(id: String, at date: Date, title: String, body: String) {
        let interval = date.timeIntervalSinceNow
        guard interval > 1 else { return }
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: interval, repeats: false)
        UNUserNotificationCenter.current().add(
            UNNotificationRequest(identifier: id, content: content, trigger: trigger)
        )
    }

    // MARK: - Quest reminders

    private static let questReminderPrefix = "timepay.quest.reminder."

    /// Rebuild all quest reminder notifications from current goals.
    /// Never captures a caller's `ModelContext` across UNUserNotificationCenter callbacks (crash risk on tap/launch).
    @MainActor
    static func rescheduleAllQuestReminders(in context: ModelContext? = nil) {
        requestPermissionIfNeeded()
        _ = context // Call sites may pass UI context; we always reschedule via a fresh MainActor context.
        Task { @MainActor in
            await rescheduleAllQuestRemindersIsolated()
        }
    }

    @MainActor
    private static func rescheduleAllQuestRemindersIsolated() async {
        let pending = await withCheckedContinuation { (cont: CheckedContinuation<[UNNotificationRequest], Never>) in
            UNUserNotificationCenter.current().getPendingNotificationRequests { reqs in
                cont.resume(returning: reqs)
            }
        }
        let ids = pending.map(\.identifier).filter { $0.hasPrefix(questReminderPrefix) }
        if !ids.isEmpty {
            UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: ids)
        }
        let context = ModelContext(SharedModelContainer.shared)
        PaymentService.shared.ensureSeedData(in: context)
        scheduleQuestRemindersNow(in: context)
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
            let goalId = goal.id
            let title = goal.title
            let reminderSlots = goal.reminderMinutesOfDay
            let doneToday = engine.isGoalDone(goalId, dayKey: day, in: context)
            for minutes in reminderSlots {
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

                let id = "\(questReminderPrefix)\(goalId.uuidString).\(minutes)"
                let content = UNMutableNotificationContent()
                content.title = "Quest-Erinnerung"
                content.body = "Zeit für „\(title)“ — öffne TIMEPAY und hak ab."
                content.sound = .default
                content.userInfo = ["timepay": "quest", "goalId": goalId.uuidString]
                content.threadIdentifier = "timepay.quests"

                // One-shot; reschedule on next app open / quest edit.
                let trigger = UNTimeIntervalNotificationTrigger(timeInterval: interval, repeats: false)
                UNUserNotificationCenter.current().add(
                    UNNotificationRequest(identifier: id, content: content, trigger: trigger)
                )
            }
        }
    }

    // MARK: - Zeitvertrag reminders

    private static let zeitvertragReminderPrefix = "timepay.zeitvertrag.reminder."

    @MainActor
    static func rescheduleZeitvertragReminders(for contract: Zeitvertrag) {
        requestPermissionIfNeeded()
        cancelZeitvertragReminders(for: contract.id)
        guard contract.status == .active else { return }
        let cal = Calendar.current
        let now = Date()
        let title = contract.title
        for minutes in contract.reminderMinutesOfDay {
            var comps = DateComponents()
            comps.hour = minutes / 60
            comps.minute = minutes % 60
            guard let fire = cal.nextDate(
                after: now.addingTimeInterval(-60),
                matching: comps,
                matchingPolicy: .nextTime
            ) else { continue }
            let interval = fire.timeIntervalSinceNow
            guard interval > 15 else { continue }
            // Don't schedule past contract end
            if contract.endsAt > 0, fire.timeIntervalSince1970 > contract.endsAt { continue }

            let content = UNMutableNotificationContent()
            content.title = "Zeitvertrag"
            content.body = "„\(title)“ läuft noch — halte deine Regeln heute ein."
            content.sound = .default
            content.userInfo = ["timepay": "zeitvertrag", "contractId": contract.id.uuidString]
            let trigger = UNTimeIntervalNotificationTrigger(timeInterval: interval, repeats: false)
            UNUserNotificationCenter.current().add(
                UNNotificationRequest(
                    identifier: "\(zeitvertragReminderPrefix)\(contract.id.uuidString).\(minutes)",
                    content: content,
                    trigger: trigger
                )
            )
        }
    }

    @MainActor
    static func cancelZeitvertragReminders(for contractId: UUID) {
        let prefix = "\(zeitvertragReminderPrefix)\(contractId.uuidString)."
        Task { @MainActor in
            let pending = await withCheckedContinuation { (cont: CheckedContinuation<[UNNotificationRequest], Never>) in
                UNUserNotificationCenter.current().getPendingNotificationRequests { reqs in
                    cont.resume(returning: reqs)
                }
            }
            let ids = pending.map(\.identifier).filter { $0.hasPrefix(prefix) }
            if !ids.isEmpty {
                UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: ids)
            }
        }
    }

    @MainActor
    static func cancelQuestReminders(for goalId: UUID) {
        let prefix = "\(questReminderPrefix)\(goalId.uuidString)."
        Task { @MainActor in
            let pending = await withCheckedContinuation { (cont: CheckedContinuation<[UNNotificationRequest], Never>) in
                UNUserNotificationCenter.current().getPendingNotificationRequests { reqs in
                    cont.resume(returning: reqs)
                }
            }
            let ids = pending.map(\.identifier).filter { $0.hasPrefix(prefix) }
            if !ids.isEmpty {
                UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: ids)
            }
        }
    }

    // MARK: - Life Garden reminders

    private static let lifeGardenWaterId = "timepay.lifegarden.water"
    private static let lifeGardenHarvestId = "timepay.lifegarden.harvest"
    private static let lifeGardenCareId = "timepay.lifegarden.care"
    private static let lifeGardenLastReminderKey = "timepay.lifegarden.lastWaterReminder"
    private static let lifeGardenLastHarvestNudgeKey = "timepay.lifegarden.lastHarvestNudge"
    private static let lifeGardenLastCareNudgeKey = "timepay.lifegarden.lastCareNudge"

    @MainActor
    static func rescheduleLifeGardenWaterReminder(in context: ModelContext) {
        rescheduleLifeGardenReminders(in: context)
    }

    @MainActor
    static func rescheduleLifeGardenReminders(in context: ModelContext) {
        requestPermissionIfNeeded()
        let ids = [lifeGardenWaterId, lifeGardenHarvestId, lifeGardenCareId]
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: ids)

        let plants = LifeGardenService.allPlants(in: context)
        guard !plants.isEmpty else { return }
        let now = Date().timeIntervalSince1970

        if let thirsty = plants.first(where: \.needsWater) {
            let last = UserDefaults.standard.double(forKey: lifeGardenLastReminderKey)
            if last <= 0 || now - last >= 12 * 3600 {
                let content = UNMutableNotificationContent()
                content.title = "Life Garden"
                content.body = "\(thirsty.displayName) braucht Wasser."
                content.sound = .default
                content.userInfo = ["timepay": "lifegarden"]
                let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 2 * 3600, repeats: false)
                UNUserNotificationCenter.current().add(
                    UNNotificationRequest(identifier: lifeGardenWaterId, content: content, trigger: trigger)
                )
                UserDefaults.standard.set(now, forKey: lifeGardenLastReminderKey)
            }
        }

        if let ripe = plants.first(where: \.canHarvest) {
            let last = UserDefaults.standard.double(forKey: lifeGardenLastHarvestNudgeKey)
            if last <= 0 || now - last >= 16 * 3600 {
                let content = UNMutableNotificationContent()
                content.title = "Life Garden · Ernte"
                content.body = "\(ripe.displayName) ist erntereif — tippen zum Ernten (+1 Min)."
                content.sound = .default
                content.userInfo = ["timepay": "lifegarden"]
                let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 45 * 60, repeats: false)
                UNUserNotificationCenter.current().add(
                    UNNotificationRequest(identifier: lifeGardenHarvestId, content: content, trigger: trigger)
                )
                UserDefaults.standard.set(now, forKey: lifeGardenLastHarvestNudgeKey)
            }
        }

        // Soft daily care nudge if any plant exists and none need urgent water/harvest.
        if !plants.contains(where: \.needsWater), !plants.contains(where: \.canHarvest) {
            let last = UserDefaults.standard.double(forKey: lifeGardenLastCareNudgeKey)
            if last <= 0 || now - last >= 22 * 3600 {
                let name = LifeGardenService.featuredPlant(in: context)?.displayName ?? "Deine Pflanze"
                let content = UNMutableNotificationContent()
                content.title = "Life Garden"
                content.body = "\(name) freut sich über einen kurzen Besuch."
                content.sound = .default
                content.userInfo = ["timepay": "lifegarden"]
                let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 8 * 3600, repeats: false)
                UNUserNotificationCenter.current().add(
                    UNNotificationRequest(identifier: lifeGardenCareId, content: content, trigger: trigger)
                )
                UserDefaults.standard.set(now, forKey: lifeGardenLastCareNudgeKey)
            }
        }
    }
}

