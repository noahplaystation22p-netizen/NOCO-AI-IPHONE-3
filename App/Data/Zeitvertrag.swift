import Foundation
import SwiftData

enum ZeitvertragStatus: String, Codable {
    case draft
    case active
    case completed
    case breached
    case cancelled
}

enum ZeitvertragTemplate: String, CaseIterable, Identifiable {
    case weekFocus
    case learning
    case month
    case custom

    var id: String { rawValue }

    var title: String {
        switch self {
        case .weekFocus: return "Wochenfokus"
        case .learning: return "Lernvertrag"
        case .month: return "Monatsvertrag"
        case .custom: return "Eigenbau"
        }
    }

    var subtitle: String {
        switch self {
        case .weekFocus: return "7 Tage · Limit + Bedenkzeit"
        case .learning: return "14 Tage · Zeitplan + Quests"
        case .month: return "30 Tage · strengeres Paket"
        case .custom: return "Alles selbst wählen"
        }
    }

    var defaultDays: Int {
        switch self {
        case .weekFocus: return 7
        case .learning: return 14
        case .month: return 30
        case .custom: return 7
        }
    }

    var icon: String {
        switch self {
        case .weekFocus: return "calendar"
        case .learning: return "book.fill"
        case .month: return "moon.stars.fill"
        case .custom: return "pencil.and.outline"
        }
    }
}

enum ZeitvertragLockKey: String, CaseIterable {
    case dailyLimit
    case paymentCooldown
    case adaptiveLock
    case cooling
    case schedule
    case autoDonate
    case autoSplit
    case salary
}

/// Self-commitment contract — one active at a time.
@Model
final class Zeitvertrag {
    @Attribute(.unique) var id: UUID
    var title: String
    var templateId: String
    var statusRaw: String
    var startedAt: Double
    var endsAt: Double
    var signedName: String
    var createdAt: Date

    var entryFee: Int
    var rewardMinutes: Int
    var penaltyMinutes: Int
    var penaltyOwed: Int
    var penaltyEnforcementActive: Bool

    // Optional rules (flag + value). Only flagged rules apply.
    var ruleDailyLimit: Bool
    var dailyLimitMinutes: Int

    var ruleMinEarnDaily: Bool
    var minEarnDailyMinutes: Int

    var ruleMinQuestsDaily: Bool
    var minQuestsDaily: Int

    var rulePaymentCooldown: Bool
    var paymentCooldownSeconds: Int

    var ruleAdaptiveLock: Bool
    var adaptiveWindowSeconds: Int
    var adaptiveEscalationCSV: String

    var ruleFreezeCooling: Bool

    var ruleSchedule: Bool
    var scheduleStartHour: Int
    var scheduleEndHour: Int

    var ruleAutoDonate: Bool
    var autoDonateMode: String
    var autoDonatePercent: Int
    var autoDonateFixedMinutes: Int
    var autoDonateHour: Int

    var ruleAutoSplit: Bool
    var autoSplitSalaryPercent: Int
    var autoSplitQuestPercent: Int
    var autoSplitFreezePercent: Int

    var ruleSalaryOverride: Bool
    var salaryAmountMinutes: Int
    var salaryFrequency: String

    var ruleDailyFreezeMinutes: Bool
    var dailyFreezeMinutes: Int

    /// Comma-separated minute-of-day reminders (max 3).
    var reminderMinutesCSV: String

    /// JSON snapshot of settings before apply (for restore on success).
    var settingsSnapshotJSON: String

    /// Day keys where daily obligations were satisfied (CSV).
    var fulfilledDayKeysCSV: String

    /// Last day key evaluated for breach.
    var lastEvaluatedDayKey: String

    init(
        title: String = "Zeitvertrag",
        templateId: String = ZeitvertragTemplate.custom.rawValue
    ) {
        self.id = UUID()
        self.title = title
        self.templateId = templateId
        self.statusRaw = ZeitvertragStatus.draft.rawValue
        self.startedAt = 0
        self.endsAt = 0
        self.signedName = ""
        self.createdAt = .now
        self.entryFee = 0
        self.rewardMinutes = 0
        self.penaltyMinutes = 0
        self.penaltyOwed = 0
        self.penaltyEnforcementActive = false

        self.ruleDailyLimit = false
        self.dailyLimitMinutes = 30
        self.ruleMinEarnDaily = false
        self.minEarnDailyMinutes = 10
        self.ruleMinQuestsDaily = false
        self.minQuestsDaily = 2
        self.rulePaymentCooldown = false
        self.paymentCooldownSeconds = 60
        self.ruleAdaptiveLock = false
        self.adaptiveWindowSeconds = 300
        self.adaptiveEscalationCSV = AdaptivePayLock.defaultStepsCSV
        self.ruleFreezeCooling = false
        self.ruleSchedule = false
        self.scheduleStartHour = 18
        self.scheduleEndHour = 21
        self.ruleAutoDonate = false
        self.autoDonateMode = "fixed"
        self.autoDonatePercent = 5
        self.autoDonateFixedMinutes = 5
        self.autoDonateHour = 21
        self.ruleAutoSplit = false
        self.autoSplitSalaryPercent = 50
        self.autoSplitQuestPercent = 0
        self.autoSplitFreezePercent = 100
        self.ruleSalaryOverride = false
        self.salaryAmountMinutes = 60
        self.salaryFrequency = "weekly"
        self.ruleDailyFreezeMinutes = false
        self.dailyFreezeMinutes = 10
        self.reminderMinutesCSV = "540,900,1200"
        self.settingsSnapshotJSON = ""
        self.fulfilledDayKeysCSV = ""
        self.lastEvaluatedDayKey = ""
    }

    var status: ZeitvertragStatus {
        get { ZeitvertragStatus(rawValue: statusRaw) ?? .draft }
        set { statusRaw = newValue.rawValue }
    }

    var template: ZeitvertragTemplate {
        ZeitvertragTemplate(rawValue: templateId) ?? .custom
    }

    var isActive: Bool { status == .active }

    var endDate: Date? {
        guard endsAt > 0 else { return nil }
        return Date(timeIntervalSince1970: endsAt)
    }

    var startDate: Date? {
        guard startedAt > 0 else { return nil }
        return Date(timeIntervalSince1970: startedAt)
    }

    var remainingSeconds: Int {
        guard isActive, endsAt > 0 else { return 0 }
        return max(0, Int(ceil(endsAt - Date().timeIntervalSince1970)))
    }

    var durationDays: Int {
        guard startedAt > 0, endsAt > startedAt else { return 0 }
        return max(1, Int(ceil((endsAt - startedAt) / 86_400.0)))
    }

    var reminderMinutesOfDay: [Int] {
        get {
            reminderMinutesCSV
                .split(separator: ",")
                .compactMap { Int($0.trimmingCharacters(in: .whitespaces)) }
                .filter { (0..<24 * 60).contains($0) }
                .prefix(3)
                .map { $0 }
        }
        set {
            reminderMinutesCSV = Array(newValue.prefix(3)).map(String.init).joined(separator: ",")
        }
    }

    var fulfilledDayKeys: [String] {
        get {
            fulfilledDayKeysCSV
                .split(separator: ",")
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                .filter { !$0.isEmpty }
        }
        set {
            fulfilledDayKeysCSV = Array(Set(newValue)).sorted().joined(separator: ",")
        }
    }

    var enabledRuleCount: Int {
        [
            ruleDailyLimit, ruleMinEarnDaily, ruleMinQuestsDaily, rulePaymentCooldown,
            ruleAdaptiveLock, ruleFreezeCooling, ruleSchedule, ruleAutoDonate,
            ruleAutoSplit, ruleSalaryOverride, ruleDailyFreezeMinutes
        ].filter { $0 }.count
    }
}

struct ZeitvertragEconomics: Equatable {
    var days: Int
    var entryFee: Int
    var rewardMinutes: Int
    var penaltyMinutes: Int
    var eligibleForReward: Bool
}

struct ZeitvertragSettingsSnapshot: Codable {
    var dailyLimitMinutes: Int
    var dailyLimitSplitEnabled: Bool?
    var dailyLimitWeekdayMinutes: Int?
    var dailyLimitWeekendMinutes: Int?
    var paymentCooldownSeconds: Int
    var adaptivePayLockEnabled: Bool
    var adaptivePayWindowSeconds: Int
    var adaptivePayEscalationCSV: String
    var autoDonateEnabled: Bool
    var autoDonatePaused: Bool
    var autoDonateMode: String
    var autoDonatePercent: Int
    var autoDonateFixedMinutes: Int
    var autoDonateHour: Int
    var autoSplitSalaryPercent: Int
    var autoSplitQuestPercent: Int
    var autoSplitFreezePercent: Int
    var salaryEnabled: Bool
    var salaryAmountMinutes: Int
    var salaryFrequency: String
    var coolingRulesJSON: String
    var scheduleContractId: String?
}
