import AppIntents
import SwiftData
import Foundation

// MARK: - Shared helpers

enum TimepayIntentPay {
    /// Opens confirm UI (Volume↑↑ → Face ID → debit → unlock). Does not debit yet.
    @MainActor
    static func openConfirm(minutes: Int) {
        // Shortcuts / NFC-Automation: valid external pay request (bypasses in-app NFC gate).
        PaymentRouter.shared.presentVolumeConfirm(minutes: max(1, minutes), origin: .shortcutOrURL)
    }

    @MainActor
    static func credit(minutes: Int, note: String) -> PaymentResult {
        let context = ModelContext(SharedModelContainer.shared)
        PaymentService.shared.ensureSeedData(in: context)
        return PaymentService.shared.credit(
            amountMinutes: max(1, minutes),
            note: note.isEmpty ? "Aufstockung" : note,
            in: context
        )
    }
}

// MARK: 1) Pay any minutes (confirm flow)

struct PayScreenTimeIntent: AppIntent {
    static var title: LocalizedStringResource = "TIMEPAY: Minuten bezahlen"
    static var description = IntentDescription("Öffnet TIMEPAY: zweimal Lauter → Face ID → Zahlung.")
    static var openAppWhenRun: Bool = true

    @Parameter(title: "Minuten", default: 1)
    var minutes: Int

    @Parameter(title: "Tag ID", default: "")
    var tagId: String

    @Parameter(title: "Request ID", default: "")
    var requestId: String

    @MainActor
    func perform() async throws -> some IntentResult & ReturnsValue<Bool> & ProvidesDialog {
        TimepayIntentPay.openConfirm(minutes: minutes)
        return .result(
            value: true,
            dialog: IntentDialog(stringLiteral: "Bereit: \(minutes) Min — zweimal Lauter drücken.")
        )
    }
}

// MARK: 2–5) Fixed minute payments

struct Pay1MinuteIntent: AppIntent {
    static var title: LocalizedStringResource = "TIMEPAY: 1 Minute bezahlen"
    static var description = IntentDescription("Öffnet die 1-Minuten-Zahlung (Volume + Face ID).")
    static var openAppWhenRun: Bool = true

    @MainActor
    func perform() async throws -> some IntentResult & ReturnsValue<Bool> & ProvidesDialog {
        TimepayIntentPay.openConfirm(minutes: 1)
        return .result(value: true, dialog: IntentDialog(stringLiteral: "1 Minute — zweimal Lauter zum Bestätigen."))
    }
}

struct Pay5MinutesIntent: AppIntent {
    static var title: LocalizedStringResource = "TIMEPAY: 5 Minuten bezahlen"
    static var description = IntentDescription("Öffnet die 5-Minuten-Zahlung (Volume + Face ID).")
    static var openAppWhenRun: Bool = true

    @MainActor
    func perform() async throws -> some IntentResult & ReturnsValue<Bool> & ProvidesDialog {
        TimepayIntentPay.openConfirm(minutes: 5)
        return .result(value: true, dialog: IntentDialog(stringLiteral: "5 Minuten — zweimal Lauter zum Bestätigen."))
    }
}

struct Pay10MinutesIntent: AppIntent {
    static var title: LocalizedStringResource = "TIMEPAY: 10 Minuten bezahlen"
    static var description = IntentDescription("Öffnet die 10-Minuten-Zahlung (Volume + Face ID).")
    static var openAppWhenRun: Bool = true

    @MainActor
    func perform() async throws -> some IntentResult & ReturnsValue<Bool> & ProvidesDialog {
        TimepayIntentPay.openConfirm(minutes: 10)
        return .result(value: true, dialog: IntentDialog(stringLiteral: "10 Minuten — zweimal Lauter zum Bestätigen."))
    }
}

// MARK: 6) Pay + unlock (same confirm flow; unlock runs after Face ID success)

struct PayAndUnlockIntent: AppIntent {
    static var title: LocalizedStringResource = "TIMEPAY: Bezahlen und entsperren"
    static var description = IntentDescription("NFC-Pfad: Confirm → Face ID → Abbuchung → Unlock-Kurzbefehl.")
    static var openAppWhenRun: Bool = true

    @Parameter(title: "Minuten", default: 1)
    var minutes: Int

    @MainActor
    func perform() async throws -> some IntentResult & ReturnsValue<Bool> & ProvidesDialog {
        TimepayIntentPay.openConfirm(minutes: minutes)
        return .result(
            value: true,
            dialog: IntentDialog(stringLiteral: "Bereit: \(minutes) Min — nach Face ID startet Unlock.")
        )
    }
}

// MARK: 7) Balance

struct GetBalanceIntent: AppIntent {
    static var title: LocalizedStringResource = "TIMEPAY: Guthaben abfragen"
    static var description = IntentDescription("Gibt das aktuelle Zeitguthaben in Minuten zurück.")
    static var openAppWhenRun: Bool = false

    @MainActor
    func perform() async throws -> some IntentResult & ReturnsValue<Int> & ProvidesDialog {
        let context = ModelContext(SharedModelContainer.shared)
        PaymentService.shared.ensureSeedData(in: context)
        let balance = PaymentService.shared.balance(in: context)
        return .result(value: balance, dialog: IntentDialog(stringLiteral: "Guthaben: \(balance) Minuten."))
    }
}

// MARK: 8) Enough balance?

struct HasEnoughBalanceIntent: AppIntent {
    static var title: LocalizedStringResource = "TIMEPAY: Genug Guthaben?"
    static var description = IntentDescription("Prüft, ob mindestens N Minuten verfügbar sind.")
    static var openAppWhenRun: Bool = false

    @Parameter(title: "Minuten", default: 1)
    var minutes: Int

    @MainActor
    func perform() async throws -> some IntentResult & ReturnsValue<Bool> & ProvidesDialog {
        let context = ModelContext(SharedModelContainer.shared)
        PaymentService.shared.ensureSeedData(in: context)
        let balance = PaymentService.shared.balance(in: context)
        let ok = balance >= max(1, minutes)
        let dialog: IntentDialog = ok
            ? IntentDialog(stringLiteral: "Genug Guthaben (\(balance) Min).")
            : IntentDialog(stringLiteral: "Zu wenig Guthaben (\(balance) Min).")
        return .result(value: ok, dialog: dialog)
    }
}

// MARK: 9) Credit minutes

struct AddCreditIntent: AppIntent {
    static var title: LocalizedStringResource = "TIMEPAY: Guthaben aufstocken"
    static var description = IntentDescription("Addiert Minuten zum Zeitkonto (z. B. nach einer Aktivität).")
    static var openAppWhenRun: Bool = false

    @Parameter(title: "Minuten", default: 10)
    var minutes: Int

    @Parameter(title: "Notiz", default: "Aufstockung")
    var note: String

    @MainActor
    func perform() async throws -> some IntentResult & ReturnsValue<Int> & ProvidesDialog {
        let result = TimepayIntentPay.credit(minutes: minutes, note: note)
        return .result(
            value: result.balanceAfter,
            dialog: IntentDialog(stringLiteral: "+\(minutes) Min. Rest \(result.balanceAfter).")
        )
    }
}

// MARK: 10) Today's spend

struct GetTodaySpentIntent: AppIntent {
    static var title: LocalizedStringResource = "TIMEPAY: Heutiger Verbrauch"
    static var description = IntentDescription("Summiert heute abgebuchte Minuten.")
    static var openAppWhenRun: Bool = false

    @MainActor
    func perform() async throws -> some IntentResult & ReturnsValue<Int> & ProvidesDialog {
        let context = ModelContext(SharedModelContainer.shared)
        PaymentService.shared.ensureSeedData(in: context)
        let start = Calendar.current.startOfDay(for: Date())
        let txs = PaymentService.shared.recentTransactions(in: context, limit: 200)
        let spent = txs
            .filter { $0.kindValue == .debit && $0.statusValue == .posted && $0.createdAt >= start }
            .reduce(0) { $0 + $1.amountMinutes }
        return .result(value: spent, dialog: IntentDialog(stringLiteral: "Heute verbraucht: \(spent) Minuten."))
    }
}

// MARK: 11) Run unlock shortcut only

struct RunUnlockShortcutIntent: AppIntent {
    static var title: LocalizedStringResource = "TIMEPAY: Unlock-Kurzbefehl starten"
    static var description = IntentDescription("Startet nur den hinterlegten Unlock-Kurzbefehl (ohne Abbuchung).")
    static var openAppWhenRun: Bool = false

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let context = ModelContext(SharedModelContainer.shared)
        PaymentService.shared.ensureSeedData(in: context)
        let name = PaymentService.shared.settings(in: context).unlockShortcutName
        PaymentService.shared.openUnlockShortcut(named: name)
        return .result(dialog: IntentDialog(stringLiteral: "Unlock-Kurzbefehl „\(name)“ gestartet."))
    }
}

// MARK: 12) Freeze — opens the gate sheet (duration stays in the app)

struct StartAccountFreezeIntent: AppIntent {
    static var title: LocalizedStringResource = "TIMEPAY: Konto einfrieren"
    static var description = IntentDescription("Öffnet TIMEPAY, damit du das Konto einfrieren kannst.")
    static var openAppWhenRun: Bool = true

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        PaymentRouter.shared.requestFreeze()
        return .result(dialog: IntentDialog(stringLiteral: "Konto einfrieren — Dauer in TIMEPAY wählen."))
    }
}

// MARK: 13) Complete first pending must-do quest

struct CompleteMustDoQuestIntent: AppIntent {
    static var title: LocalizedStringResource = "TIMEPAY: Pflicht-Quest erledigen"
    static var description = IntentDescription("Hakt die erste offene Unbedingt-Quest für heute ab.")
    static var openAppWhenRun: Bool = false

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let context = ModelContext(SharedModelContainer.shared)
        PaymentService.shared.ensureSeedData(in: context)
        guard let goal = QuestPaymentGate.pendingMustDo(in: context).first else {
            return .result(dialog: IntentDialog(stringLiteral: "Keine offene Pflicht-Quest."))
        }
        let result = QuestRewardEngine.shared.completeGoal(goal, in: context)
        return .result(dialog: IntentDialog(stringLiteral: result.message))
    }
}

// MARK: 14) Open credit sheet

struct OpenCreditIntent: AppIntent {
    static var title: LocalizedStringResource = "TIMEPAY: Kredit öffnen"
    static var description = IntentDescription("Öffnet den Kredit-Bildschirm in TIMEPAY.")
    static var openAppWhenRun: Bool = true

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        PaymentRouter.shared.requestCredit()
        return .result(dialog: IntentDialog(stringLiteral: "Kredit — Laufzeit und Tilgung in TIMEPAY wählen."))
    }
}

// MARK: 15) Repay open credit

struct RepayCreditIntent: AppIntent {
    static var title: LocalizedStringResource = "TIMEPAY: Kredit tilgen"
    static var description = IntentDescription("Zahlt offenen Kredit mit verfügbarem Guthaben zurück.")
    static var openAppWhenRun: Bool = false

    @MainActor
    func perform() async throws -> some IntentResult & ReturnsValue<Int> & ProvidesDialog {
        let context = ModelContext(SharedModelContainer.shared)
        PaymentService.shared.ensureSeedData(in: context)
        _ = CreditService.processDailyState(in: context)
        let paid = CreditService.collectAvailable(in: context)
        let owed = PaymentService.shared.settings(in: context).creditRepayMinutes
        if paid > 0 {
            return .result(
                value: paid,
                dialog: IntentDialog(stringLiteral: "Zurückgezahlt: \(paid) Min. Noch offen: \(owed) Min.")
            )
        }
        let dialog = owed > 0
            ? "Noch \(owed) Min Schulden — kein Guthaben zum Tilgen."
            : "Kein offener Kredit."
        return .result(value: 0, dialog: IntentDialog(stringLiteral: dialog))
    }
}

// MARK: 16) Streak

struct GetStreakIntent: AppIntent {
    static var title: LocalizedStringResource = "TIMEPAY: Streak abfragen"
    static var description = IntentDescription("Gibt die aktuelle Streak in Tagen zurück.")
    static var openAppWhenRun: Bool = false

    @MainActor
    func perform() async throws -> some IntentResult & ReturnsValue<Int> & ProvidesDialog {
        let context = ModelContext(SharedModelContainer.shared)
        PaymentService.shared.ensureSeedData(in: context)
        let days = PaymentService.shared.settings(in: context).streakCount
        let unit = days == 1 ? "Tag" : "Tage"
        return .result(value: days, dialog: IntentDialog(stringLiteral: "Streak: \(days) \(unit)."))
    }
}

// MARK: App Shortcuts catalog (~10 building blocks)

struct TIMEPAYAppShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: Pay1MinuteIntent(),
            phrases: ["1 Minute mit \(.applicationName) bezahlen", "Pay 1 minute with \(.applicationName)"],
            shortTitle: "1 Minute",
            systemImageName: "1.circle.fill"
        )
        AppShortcut(
            intent: Pay5MinutesIntent(),
            phrases: ["5 Minuten mit \(.applicationName) bezahlen"],
            shortTitle: "5 Minuten",
            systemImageName: "5.circle.fill"
        )
        AppShortcut(
            intent: Pay10MinutesIntent(),
            phrases: ["10 Minuten mit \(.applicationName) bezahlen"],
            shortTitle: "10 Minuten",
            systemImageName: "10.circle.fill"
        )
        AppShortcut(
            intent: PayScreenTimeIntent(),
            phrases: ["Minuten mit \(.applicationName) bezahlen", "Pay screen time with \(.applicationName)"],
            shortTitle: "Minuten bezahlen",
            systemImageName: "wave.3.right"
        )
        AppShortcut(
            intent: PayAndUnlockIntent(),
            phrases: ["Bezahlen und entsperren mit \(.applicationName)"],
            shortTitle: "Pay + Unlock",
            systemImageName: "lock.open.fill"
        )
        AppShortcut(
            intent: GetBalanceIntent(),
            phrases: ["Guthaben von \(.applicationName)", "TIMEPAY balance with \(.applicationName)"],
            shortTitle: "Guthaben",
            systemImageName: "coloncurrencysign.circle"
        )
        AppShortcut(
            intent: GetStreakIntent(),
            phrases: [
                "Streak von \(.applicationName)",
                "Wie lang ist meine Streak in \(.applicationName)"
            ],
            shortTitle: "Streak",
            systemImageName: "flame.fill"
        )
        AppShortcut(
            intent: StartAccountFreezeIntent(),
            phrases: [
                "Konto einfrieren mit \(.applicationName)",
                "Freeze mit \(.applicationName)"
            ],
            shortTitle: "Einfrieren",
            systemImageName: "snowflake"
        )
        AppShortcut(
            intent: OpenCreditIntent(),
            phrases: [
                "Kredit mit \(.applicationName)",
                "Zeitkredit öffnen mit \(.applicationName)"
            ],
            shortTitle: "Kredit",
            systemImageName: "banknote.fill"
        )
        AppShortcut(
            intent: RepayCreditIntent(),
            phrases: [
                "Kredit tilgen mit \(.applicationName)",
                "Kredit zurückzahlen mit \(.applicationName)"
            ],
            shortTitle: "Kredit tilgen",
            systemImageName: "arrow.down.circle.fill"
        )
    }
}
