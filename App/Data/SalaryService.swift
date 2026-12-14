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
    static func periodKey(for frequency: SalaryFrequency, date: Date = Date(), settings: AppSettings) -> String {
        let cal = Calendar.current
        let hour = clampedHour(settings.salaryPayHour)
        switch frequency {
        case .daily:
            // Day rolls at salaryPayHour — before that hour it still belongs to the previous pay day.
            return AppDayClock.dayKey(for: date, resetHour: hour, calendar: cal)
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

    static func scheduleSummary(frequency: SalaryFrequency, settings: AppSettings) -> String {
        let hour = AppDayClock.hourLabel(settings.salaryPayHour)
        switch frequency {
        case .daily:
            return "Jeden Tag um \(hour)"
        case .weekly:
            return "Jeden \(AppDayClock.weekdayTitle(settings.salaryWeekday)) um \(hour)"
        case .monthly:
            return "Am \(clampedMonthDay(settings.salaryMonthDay)). um \(hour)"
        }
    }

    /// Credits salary minutes once per period after the configured weekday/day + hour.
    @discardableResult
    static func applyIfNeeded(in context: ModelContext) -> Int {
        let settings = PaymentService.shared.settings(in: context)
        guard settings.salaryEnabled, settings.salaryAmountMinutes > 0 else { return 0 }
        let freq = SalaryFrequency(rawValue: settings.salaryFrequency) ?? .weekly
        guard let payAt = payMoment(inSamePeriodAs: Date(), frequency: freq, settings: settings) else { return 0 }
        guard Date() >= payAt else { return 0 }

        let key = periodKey(for: freq, settings: settings)
        guard settings.salaryLastPaidKey != key else { return 0 }

        let amount = settings.salaryAmountMinutes
        _ = PaymentService.shared.credit(
            amountMinutes: amount,
            note: "Gehalt (\(freq.title)) +\(amount) Min",
            autoSplit: .salary,
            in: context
        )
        settings.salaryLastPaidKey = key
        try? context.save()
        PaymentService.shared.syncSharedBalance(in: context)
        TimepayNotifier.notifySalaryReceived(amount: amount, frequencyTitle: freq.title)
        rescheduleReminder(in: context)
        return amount
    }

    static func rescheduleReminder(in context: ModelContext) {
        let settings = PaymentService.shared.settings(in: context)
        guard settings.salaryEnabled, settings.salaryAmountMinutes > 0 else {
            TimepayNotifier.cancelSalaryReminder()
            return
        }
        let freq = SalaryFrequency(rawValue: settings.salaryFrequency) ?? .weekly
        TimepayNotifier.scheduleNextSalaryReminder(
            frequency: freq,
            amount: settings.salaryAmountMinutes,
            settings: settings
        )
    }

    /// Next future pay moment after `from` (or the upcoming one if still upcoming this period).
    static func nextPayDate(from date: Date = Date(), frequency: SalaryFrequency, settings: AppSettings) -> Date? {
        let cal = Calendar.current
        if let current = payMoment(inSamePeriodAs: date, frequency: frequency, settings: settings), current > date {
            return current
        }
        switch frequency {
        case .daily:
            let tomorrow = cal.date(byAdding: .day, value: 1, to: date) ?? date
            return payMoment(inSamePeriodAs: tomorrow, frequency: .daily, settings: settings)
        case .weekly:
            let nextWeek = cal.date(byAdding: .day, value: 7, to: date) ?? date
            return payMoment(inSamePeriodAs: nextWeek, frequency: .weekly, settings: settings)
        case .monthly:
            guard let nextMonth = cal.date(byAdding: .month, value: 1, to: date) else { return nil }
            return payMoment(inSamePeriodAs: nextMonth, frequency: .monthly, settings: settings)
        }
    }

    /// Pay moment for the period that contains `date` (may be in the past or future within that period).
    static func payMoment(inSamePeriodAs date: Date, frequency: SalaryFrequency, settings: AppSettings) -> Date? {
        let cal = Calendar.current
        let hour = clampedHour(settings.salaryPayHour)
        switch frequency {
        case .daily:
            var comps = cal.dateComponents([.year, .month, .day], from: date)
            comps.hour = hour
            comps.minute = 0
            comps.second = 0
            return cal.date(from: comps)
        case .weekly:
            let weekday = clampedWeekday(settings.salaryWeekday)
            var comps = cal.dateComponents([.yearForWeekOfYear, .weekOfYear], from: date)
            comps.weekday = weekday
            comps.hour = hour
            comps.minute = 0
            comps.second = 0
            return cal.date(from: comps)
        case .monthly:
            let y = cal.component(.year, from: date)
            let m = cal.component(.month, from: date)
            let dim = cal.range(of: .day, in: .month, for: date)?.count ?? 28
            let day = min(clampedMonthDay(settings.salaryMonthDay), dim)
            return cal.date(from: DateComponents(year: y, month: m, day: day, hour: hour, minute: 0, second: 0))
        }
    }

    private static func clampedHour(_ h: Int) -> Int { min(23, max(0, h)) }
    private static func clampedWeekday(_ d: Int) -> Int { min(7, max(1, d)) }
    private static func clampedMonthDay(_ d: Int) -> Int { min(31, max(1, d)) }
}
