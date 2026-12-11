import AppIntents
import SwiftData
import Foundation

// MARK: - Shared helpers

enum TimepayIntentPay {
    @MainActor
    static func pay(
        minutes: Int,
        tagId: String = "",
        requestId: String = "",
        openUnlock: Bool = false,
        showUI: Bool = true
    ) -> PaymentResult {
        let context = ModelContext(SharedModelContainer.shared)
        PaymentService.shared.ensureSeedData(in: context)

        let request = PaymentRequest(
            amountMinutes: max(1, minutes),
            tagId: tagId.isEmpty ? nil : tagId,
            requestId: requestId.isEmpty ? UUID().uuidString : requestId,
            source: .appIntent
        )
        let result = PaymentService.shared.attemptPayment(request, in: context)
        if showUI {
            PaymentRouter.shared.presentExisting(request: request, result: result)
        }
        if openUnlock, result.success {
            let name = PaymentService.shared.settings(in: context).unlockShortcutName
            PaymentService.shared.openUnlockShortcut(named: name)
        }
        return result
    }
}

// MARK: 1) Pay any minutes

struct PayScreenTimeIntent: AppIntent {
    static var title: LocalizedStringResource = "TIMEPAY: Minuten bezahlen"
    static var description = IntentDescription("Zieht Minuten vom TIMEPAY-Guthaben ab und zeigt die Zahlung.")
    static var openAppWhenRun: Bool = true

    @Parameter(title: "Minuten", default: 1)
    var minutes: Int

    @Parameter(title: "Tag ID", default: "")
    var tagId: String

    @Parameter(title: "Request ID", default: "")
    var requestId: String

    @MainActor
    func perform() async throws -> some IntentResult & ReturnsValue<Bool> & ProvidesDialog {
        let result = TimepayIntentPay.pay(minutes: minutes, tagId: tagId, requestId: requestId)
        if result.success {
            return .result(
                value: true,
                dialog: IntentDialog(stringLiteral: "Bezahlt: \(minutes) Min. Rest \(result.balanceAfter).")
            )
        }
        return .result(value: false, dialog: IntentDialog(stringLiteral: result.message))
    }
}

// MARK: 2–5) Fixed minute payments (easy building blocks)

struct Pay1MinuteIntent: AppIntent {
    static var title: LocalizedStringResource = "TIMEPAY: 1 Minute bezahlen"
    static var description = IntentDescription("Zahlt genau 1 Minute Bildschirmzeit.")
    static var openAppWhenRun: Bool = true

    @MainActor
    func perform() async throws -> some IntentResult & ReturnsValue<Bool> & ProvidesDialog {
        let result = TimepayIntentPay.pay(minutes: 1)
        let dialog: IntentDialog = result.success ? "1 Minute bezahlt." : IntentDialog(stringLiteral: result.message)
        return .result(value: result.success, dialog: dialog)
    }
}

struct Pay2MinutesIntent: AppIntent {
    static var title: LocalizedStringResource = "TIMEPAY: 2 Minuten bezahlen"
    static var description = IntentDescription("Zahlt genau 2 Minuten Bildschirmzeit.")
    static var openAppWhenRun: Bool = true

    @MainActor
    func perform() async throws -> some IntentResult & ReturnsValue<Bool> & ProvidesDialog {
        let result = TimepayIntentPay.pay(minutes: 2)
        let dialog: IntentDialog = result.success ? "2 Minuten bezahlt." : IntentDialog(stringLiteral: result.message)
        return .result(value: result.success, dialog: dialog)
    }
}

struct Pay3MinutesIntent: AppIntent {
    static var title: LocalizedStringResource = "TIMEPAY: 3 Minuten bezahlen"
    static var description = IntentDescription("Zahlt genau 3 Minuten Bildschirmzeit.")
    static var openAppWhenRun: Bool = true

    @MainActor
    func perform() async throws -> some IntentResult & ReturnsValue<Bool> & ProvidesDialog {
        let result = TimepayIntentPay.pay(minutes: 3)
        let dialog: IntentDialog = result.success ? "3 Minuten bezahlt." : IntentDialog(stringLiteral: result.message)
        return .result(value: result.success, dialog: dialog)
    }
}

struct Pay5MinutesIntent: AppIntent {
    static var title: LocalizedStringResource = "TIMEPAY: 5 Minuten bezahlen"
    static var description = IntentDescription("Zahlt genau 5 Minuten Bildschirmzeit.")
    static var openAppWhenRun: Bool = true

    @MainActor
    func perform() async throws -> some IntentResult & ReturnsValue<Bool> & ProvidesDialog {
        let result = TimepayIntentPay.pay(minutes: 5)
        let dialog: IntentDialog = result.success ? "5 Minuten bezahlt." : IntentDialog(stringLiteral: result.message)
        return .result(value: result.success, dialog: dialog)
    }
}

// MARK: 6) Pay + unlock shortcut in one step

struct PayAndUnlockIntent: AppIntent {
    static var title: LocalizedStringResource = "TIMEPAY: Bezahlen und entsperren"
    static var description = IntentDescription("Zieht Minuten ab und startet den Unlock-Kurzbefehl (z. B. Jomo 1 Minute).")
    static var openAppWhenRun: Bool = true

    @Parameter(title: "Minuten", default: 1)
    var minutes: Int

    @MainActor
    func perform() async throws -> some IntentResult & ReturnsValue<Bool> & ProvidesDialog {
        let result = TimepayIntentPay.pay(minutes: minutes, openUnlock: true)
        if result.success {
            return .result(
                value: true,
                dialog: IntentDialog(stringLiteral: "Bezahlt \(minutes) Min und Unlock gestartet.")
            )
        }
        return .result(value: false, dialog: IntentDialog(stringLiteral: result.message))
    }
}

// MARK: 7) Balance (no UI)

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
        let context = ModelContext(SharedModelContainer.shared)
        PaymentService.shared.ensureSeedData(in: context)
        let result = PaymentService.shared.credit(
            amountMinutes: max(1, minutes),
            note: note.isEmpty ? "Aufstockung" : note,
            in: context
        )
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
            intent: Pay2MinutesIntent(),
            phrases: ["2 Minuten mit \(.applicationName) bezahlen"],
            shortTitle: "2 Minuten",
            systemImageName: "2.circle.fill"
        )
        AppShortcut(
            intent: Pay3MinutesIntent(),
            phrases: ["3 Minuten mit \(.applicationName) bezahlen"],
            shortTitle: "3 Minuten",
            systemImageName: "3.circle.fill"
        )
        AppShortcut(
            intent: Pay5MinutesIntent(),
            phrases: ["5 Minuten mit \(.applicationName) bezahlen"],
            shortTitle: "5 Minuten",
            systemImageName: "5.circle.fill"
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
            intent: HasEnoughBalanceIntent(),
            phrases: ["Genug Guthaben in \(.applicationName)"],
            shortTitle: "Genug Guthaben?",
            systemImageName: "checkmark.seal"
        )
        AppShortcut(
            intent: AddCreditIntent(),
            phrases: ["Guthaben aufstocken mit \(.applicationName)"],
            shortTitle: "Aufstocken",
            systemImageName: "plus.circle.fill"
        )
        AppShortcut(
            intent: GetTodaySpentIntent(),
            phrases: ["Heutiger Verbrauch in \(.applicationName)"],
            shortTitle: "Heute verbraucht",
            systemImageName: "chart.bar"
        )
        AppShortcut(
            intent: RunUnlockShortcutIntent(),
            phrases: ["Unlock mit \(.applicationName)"],
            shortTitle: "Unlock starten",
            systemImageName: "arrow.up.lock.open"
        )
    }
}
