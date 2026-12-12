import Foundation
import SwiftData

enum SalaryFrequency: String, CaseIterable, Identifiable {
    case daily
    case weekly
    case monthly

    var id: String { rawValue }

    var title: String {
        switch self {
        case .daily: return "Täglich"
        case .weekly: return "Wöchentlich"
        case .monthly: return "Monatlich"
        }
    }
}

enum TopUpLockDuration: CaseIterable, Identifiable {
    case m30, h1, h5, h10, h24, h48, h72
    case w1, w2, w3, w4
    case mo2, mo6

    var id: String { label }

    var seconds: TimeInterval {
        switch self {
        case .m30: return 30 * 60
        case .h1: return 3600
        case .h5: return 5 * 3600
        case .h10: return 10 * 3600
        case .h24: return 24 * 3600
        case .h48: return 48 * 3600
        case .h72: return 72 * 3600
        case .w1: return 7 * 24 * 3600
        case .w2: return 14 * 24 * 3600
        case .w3: return 21 * 24 * 3600
        case .w4: return 28 * 24 * 3600
        case .mo2: return 60 * 24 * 3600
        case .mo6: return 180 * 24 * 3600
        }
    }

    var label: String {
        switch self {
        case .m30: return "30 Minuten"
        case .h1: return "1 Stunde"
        case .h5: return "5 Stunden"
        case .h10: return "10 Stunden"
        case .h24: return "24 Stunden"
        case .h48: return "48 Stunden"
        case .h72: return "72 Stunden"
        case .w1: return "1 Woche"
        case .w2: return "2 Wochen"
        case .w3: return "3 Wochen"
        case .w4: return "4 Wochen"
        case .mo2: return "2 Monate"
        case .mo6: return "6 Monate"
        }
    }
}

@MainActor
enum SalaryService {
    static func periodKey(for frequency: SalaryFrequency, date: Date = Date()) -> String {
        let cal = Calendar.current
        switch frequency {
        case .daily:
            return PaymentService.dayKey(for: date)
        case .weekly:
            let y = cal.component(.yearForWeekOfYear, from: date)
            let w = cal.component(.weekOfYear, from: date)
            return String(format: "%04d-W%02d", y, w)
        case .monthly:
            let y = cal.component(.year, from: date)
            let m = cal.component(.month, from: date)
            return String(format: "%04d-%02d", y, m)
        }
    }

    /// Credits salary minutes once per period when enabled.
    @discardableResult
    static func applyIfNeeded(in context: ModelContext) -> Int {
        let settings = PaymentService.shared.settings(in: context)
        guard settings.salaryEnabled, settings.salaryAmountMinutes > 0 else { return 0 }
        let freq = SalaryFrequency(rawValue: settings.salaryFrequency) ?? .weekly
        let key = periodKey(for: freq)
        guard settings.salaryLastPaidKey != key else { return 0 }

        let amount = settings.salaryAmountMinutes
        _ = PaymentService.shared.credit(
            amountMinutes: amount,
            note: "Gehalt (\(freq.title)) +\(amount) Min",
            in: context
        )
        settings.salaryLastPaidKey = key
        try? context.save()
        PaymentService.shared.syncSharedBalance(in: context)
        TimepayNotifier.notifySalaryReceived(amount: amount, frequencyTitle: freq.title)
        TimepayNotifier.scheduleNextSalaryReminder(frequency: freq, amount: amount)
        return amount
    }

    static func rescheduleReminder(in context: ModelContext) {
        let settings = PaymentService.shared.settings(in: context)
        guard settings.salaryEnabled, settings.salaryAmountMinutes > 0 else {
            TimepayNotifier.cancelSalaryReminder()
            return
        }
        let freq = SalaryFrequency(rawValue: settings.salaryFrequency) ?? .weekly
        TimepayNotifier.scheduleNextSalaryReminder(frequency: freq, amount: settings.salaryAmountMinutes)
    }
}
