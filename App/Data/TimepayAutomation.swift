import Foundation
import SwiftData

/// Income sources that can auto-route a share into the savings account.
enum AutoSplitIncome: String, CaseIterable, Identifiable {
    case salary
    case quest
    case freezeBonus

    var id: String { rawValue }

    var title: String {
        switch self {
        case .salary: return "Gehalt"
        case .quest: return "Quests"
        case .freezeBonus: return "Freeze Bonus"
        }
    }

    var subtitle: String {
        switch self {
        case .salary: return "Monats-/Wochen-/Tagesgehalt"
        case .quest: return "Quest- und Gruppenbelohnungen"
        case .freezeBonus: return "Bonus nach Konto-Freeze"
        }
    }

    var icon: String {
        switch self {
        case .salary: return "banknote"
        case .quest: return "checklist"
        case .freezeBonus: return "snowflake"
        }
    }
}

/// Auto-split newly earned minutes to savings + daily symbolic time donation.
@MainActor
enum TimepayAutomation {

    static func percent(for source: AutoSplitIncome, settings: AppSettings) -> Int {
        switch source {
        case .salary: return clampPercent(settings.autoSplitSalaryPercent)
        case .quest: return clampPercent(settings.autoSplitQuestPercent)
        case .freezeBonus: return clampPercent(settings.autoSplitFreezePercent)
        }
    }

    static func setPercent(_ value: Int, for source: AutoSplitIncome, settings: AppSettings) {
        let p = clampPercent(value)
        switch source {
        case .salary: settings.autoSplitSalaryPercent = p
        case .quest: settings.autoSplitQuestPercent = p
        case .freezeBonus: settings.autoSplitFreezePercent = p
        }
    }

    static func clampPercent(_ value: Int) -> Int {
        min(100, max(0, value))
    }

    static func anySplitEnabled(settings: AppSettings) -> Bool {
        percent(for: .salary, settings: settings) > 0
            || percent(for: .quest, settings: settings) > 0
            || percent(for: .freezeBonus, settings: settings) > 0
    }

    /// After a successful credit: move `percent` of `earned` into savings as an internal transfer.
    @discardableResult
    static func applyAutoSplit(
        source: AutoSplitIncome,
        earnedMinutes: Int,
        in context: ModelContext
    ) -> Int {
        guard earnedMinutes > 0 else { return 0 }
        let settings = PaymentService.shared.settings(in: context)
        let pct = percent(for: source, settings: settings)
        guard pct > 0 else { return 0 }
        guard PaymentService.shared.isSavingsOpen(in: context) else { return 0 }

        let want = Int((Double(earnedMinutes) * Double(pct) / 100.0).rounded(.down))
        guard want > 0 else { return 0 }

        let available = PaymentService.shared.balance(in: context)
        let take = min(want, available)
        guard take > 0 else { return 0 }

        let result = PaymentService.shared.depositToSavings(
            amountMinutes: take,
            requestId: "auto-split-\(source.rawValue)-\(UUID().uuidString)",
            note: "Autom. Verteilung · \(source.title) \(take) Min",
            in: context
        )
        return result.success ? take : 0
    }

    // MARK: - Daily donate

    static func donateDayKey(settings: AppSettings, date: Date = Date()) -> String {
        // Same logical day as Quests / Zeitvertrag duties (not hard midnight).
        AppDayClock.dayKey(for: date, resetHour: settings.questDayResetHour)
    }

    static func plannedDonateAmount(settings: AppSettings, balance: Int) -> Int {
        guard settings.autoDonateEnabled, !settings.autoDonatePaused else { return 0 }
        guard balance > 0 else { return 0 }
        if settings.autoDonateMode == "percent" {
            let pct = clampPercent(settings.autoDonatePercent)
            guard pct > 0 else { return 0 }
            return min(balance, max(0, Int((Double(balance) * Double(pct) / 100.0).rounded(.down))))
        }
        return min(balance, max(0, settings.autoDonateFixedMinutes))
    }

    /// Runs at most once per calendar day after `autoDonateHour`. Never goes negative.
    @discardableResult
    static func applyDailyDonateIfNeeded(in context: ModelContext) -> Int {
        let settings = PaymentService.shared.settings(in: context)
        guard settings.autoDonateEnabled, !settings.autoDonatePaused else { return 0 }

        let now = Date()
        let hour = Calendar.current.component(.hour, from: now)
        guard hour >= min(23, max(0, settings.autoDonateHour)) else { return 0 }

        let key = donateDayKey(settings: settings, date: now)
        guard settings.autoDonateLastDayKey != key else { return 0 }

        let balance = PaymentService.shared.balance(in: context)
        let amount = plannedDonateAmount(settings: settings, balance: balance)
        guard amount > 0 else {
            // Mark day so we don't retry spam; user had 0 balance.
            settings.autoDonateLastDayKey = key
            try? context.save()
            return 0
        }

        let result = PaymentService.shared.donateMinutes(
            amountMinutes: amount,
            requestId: "auto-donate-\(key)",
            note: "Zeitspende autom. \(amount) Min",
            in: context
        )
        guard result.success, result.amountMinutes > 0 else { return 0 }

        settings.autoDonateLastDayKey = key
        settings.autoDonateLifetimeMinutes += result.amountMinutes
        try? context.save()

        TimepayNotifier.notifyAutoDonate(minutes: result.amountMinutes)
        NotificationCenter.default.post(
            name: .timepayAutoDonateCompleted,
            object: nil,
            userInfo: ["minutes": result.amountMinutes]
        )
        return result.amountMinutes
    }

    static func autoDonateStatusLine(settings: AppSettings) -> String {
        guard settings.autoDonateEnabled else { return "Aus" }
        if settings.autoDonatePaused { return "Pausiert" }
        let when = String(format: "%02d:00", min(23, max(0, settings.autoDonateHour)))
        if settings.autoDonateMode == "percent" {
            return "\(clampPercent(settings.autoDonatePercent)) % · \(when)"
        }
        return "\(max(0, settings.autoDonateFixedMinutes)) Min · \(when)"
    }

    static func autoSplitStatusLine(settings: AppSettings) -> String {
        guard anySplitEnabled(settings: settings) else { return "Aus" }
        let parts = AutoSplitIncome.allCases.compactMap { src -> String? in
            let p = percent(for: src, settings: settings)
            guard p > 0 else { return nil }
            return "\(src.title) \(p)%"
        }
        return parts.isEmpty ? "Aus" : parts.joined(separator: " · ")
    }
}
