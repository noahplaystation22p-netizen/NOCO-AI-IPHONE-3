import Foundation
import SwiftData

enum TransactionKind: String, Codable {
    case credit
    case debit
}

enum TransactionStatus: String, Codable {
    case pending
    case posted
    case failed
}

enum PaymentSource: String, Codable {
    case coreNFC
    case appIntent
    case urlScheme
    case manual
}

@Model
final class WalletState {
    var balanceMinutes: Int
    var updatedAt: Date
    /// Visual card number (spaces ok), persisted for wallet look.
    var cardNumber: String = ""
    /// CSV of owned card skin ids (always includes classic).
    var ownedCardIds: String = "classic"
    /// Active card skin id from CardCatalog.
    var selectedCardId: String = "classic"
    /// Personal savings vault (separate from spendable balance).
    var savingsOpened: Bool = false
    var savingsBalanceMinutes: Int = 0
    /// 0 = no goal.
    var savingsGoalMinutes: Int = 0

    init(balanceMinutes: Int = 0, cardNumber: String = "") {
        self.balanceMinutes = balanceMinutes
        self.updatedAt = .now
        self.cardNumber = cardNumber.isEmpty ? Self.makeCardNumber() : cardNumber
        self.ownedCardIds = "classic"
        self.selectedCardId = "classic"
        self.savingsOpened = false
        self.savingsBalanceMinutes = 0
        self.savingsGoalMinutes = 0
    }

    static func makeCardNumber() -> String {
        let parts = (0..<4).map { _ in String(format: "%04d", Int.random(in: 1000...9999)) }
        return parts.joined(separator: " ")
    }

    var ownedCardIdSet: Set<String> {
        Set(ownedCardIds.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty })
    }

    func ownsCard(_ id: String) -> Bool {
        ownedCardIdSet.contains(id) || id == "classic"
    }

    func addOwnedCard(_ id: String) {
        var set = ownedCardIdSet
        set.insert("classic")
        set.insert(id)
        ownedCardIds = set.sorted().joined(separator: ",")
    }
}

@Model
final class LedgerTransaction {
    @Attribute(.unique) var id: UUID
    var kind: String
    var amountMinutes: Int
    var status: String
    var tagId: String?
    var requestId: String?
    var source: String
    var note: String?
    var createdAt: Date

    init(
        id: UUID = UUID(),
        kind: TransactionKind,
        amountMinutes: Int,
        status: TransactionStatus,
        tagId: String? = nil,
        requestId: String? = nil,
        source: PaymentSource,
        note: String? = nil,
        createdAt: Date = .now
    ) {
        self.id = id
        self.kind = kind.rawValue
        self.amountMinutes = amountMinutes
        self.status = status.rawValue
        self.tagId = tagId
        self.requestId = requestId
        self.source = source.rawValue
        self.note = note
        self.createdAt = createdAt
    }

    var kindValue: TransactionKind { TransactionKind(rawValue: kind) ?? .debit }
    var statusValue: TransactionStatus { TransactionStatus(rawValue: status) ?? .failed }
}

@Model
final class ActivityDefinition {
    @Attribute(.unique) var id: UUID
    var name: String
    var rewardMinutes: Int
    var isEnabled: Bool
    var createdAt: Date

    init(id: UUID = UUID(), name: String, rewardMinutes: Int, isEnabled: Bool = true) {
        self.id = id
        self.name = name
        self.rewardMinutes = rewardMinutes
        self.isEnabled = isEnabled
        self.createdAt = .now
    }
}

@Model
final class NFCTagBinding {
    @Attribute(.unique) var tagUid: String
    var amountMinutes: Int
    var label: String
    var createdAt: Date

    init(tagUid: String, amountMinutes: Int, label: String) {
        self.tagUid = tagUid
        self.amountMinutes = amountMinutes
        self.label = label
        self.createdAt = .now
    }
}

@Model
final class AppSettings {
    var dailyLimitMinutes: Int
    /// When true, Mon–Fri use `dailyLimitWeekdayMinutes`, Sat–Sun use `dailyLimitWeekendMinutes`.
    var dailyLimitSplitEnabled: Bool = false
    /// Mon–Fri cap (used when `dailyLimitSplitEnabled`).
    var dailyLimitWeekdayMinutes: Int = 180
    /// Sat–Sun cap (used when `dailyLimitSplitEnabled`).
    var dailyLimitWeekendMinutes: Int = 240
    var defaultPayMinutes: Int
    var soundEnabled: Bool
    /// Pay sound: `chime` | `ping` | `soft` | `cash`
    var paySoundId: String = "chime"
    /// Decline sound: `reject` | `thud` | `buzz` | `mute`
    var declineSoundId: String = "reject"
    /// Bundled payment-sound volume, 0...1.
    var soundVolume: Double = 0.85
    var hapticProfile: String = "premium" // off | minimal | premium
    /// 1-minute unlock shortcut (legacy field name kept for migration).
    var unlockShortcutName: String
    var unlockShortcut5Min: String = ""
    var unlockShortcut10Min: String = ""
    /// Jomo/Screen-Time lock shortcut — runs on Storno (and optional natural end).
    var lockShortcutName: String = ""
    /// If false, TIMEPAY only debits; put Unlock in the same Shortcuts-Automation (faster, no second Shortcuts hop).
    var opensUnlockShortcut: Bool = true
    /// After pay: `home` | `tiktok` | `instagram` | `youtube`
    var postPayDestination: String = "stay"
    /// Show „Wie funktioniert TIMEPAY?“ each time the app launches.
    var showHowStoryOnLaunch: Bool = true
    var debounceSeconds: Int
    /// Minutes spent today (resets when dayKey changes).
    var dailySpentMinutes: Int = 0
    /// Calendar day key `yyyy-MM-dd` for the spent counter.
    var dailySpentDayKey: String = ""
    /// Max seconds between the two volume presses (default 0.9 = comfortable).
    var volumeDoubleWindow: Double = 0.9

    /// Automatic minutes “salary” (daily / weekly / monthly).
    var salaryEnabled: Bool = false
    var salaryAmountMinutes: Int = 60
    /// `daily` | `weekly` | `monthly`
    var salaryFrequency: String = "weekly"
    /// Last paid period key (yyyy-MM-dd / yyyy-'W'ww / yyyy-MM).
    var salaryLastPaidKey: String = ""
    /// Local hour (0–23) when salary may be credited for the period.
    var salaryPayHour: Int = 8
    /// Calendar weekday 1=Sunday … 7=Saturday (weekly salary).
    var salaryWeekday: Int = 6
    /// Day of month 1–31 (monthly salary; clamped to month length).
    var salaryMonthDay: Int = 1
    /// Period key that was taken as salary advance (blocks a second advance until a new period).
    var salaryAdvancePeriodKey: String = ""

    /// Hour (0–23) when Daily Quests roll to the next day (default 0 = Mitternacht).
    var questDayResetHour: Int = 0

    /// When true, Aufstocken is blocked until `topUpLockedUntil` (or forever if far future).
    var topUpDisabled: Bool = false
    /// Unix time when Aufstocken may be turned on again (0 = not locked).
    var topUpLockedUntil: Double = 0

    /// Seconds of change-protection after each daily-limit edit (0 = none).
    var limitChangeLockSeconds: Int = 0
    /// Unix time when daily limit may next be changed.
    var limitNextChangeAt: Double = 0
    /// Pending shorter lock duration; applied only after `limitNextChangeAt` (-1 = none).
    var pendingLimitLockSeconds: Int = -1

    /// Same change-protection pattern for salary edits.
    var salaryChangeLockSeconds: Int = 0
    var salaryNextChangeAt: Double = 0
    var pendingSalaryLockSeconds: Int = -1

    /// Account freeze — no pay / unlock until `accountFreezeUntil`.
    var accountFreezeActive: Bool = false
    var accountFreezeUntil: Double = 0
    var accountFreezeReason: String = ""
    var accountFreezeStartedAt: Double = 0
    /// Unique id for the current freeze episode (bonus idempotency).
    var accountFreezeId: String = ""
    /// Last freeze id that already received a Freeze Bonus.
    var lastFreezeBonusId: String = ""
    /// Per-day Freeze Bonus ledger: `yyyy-MM-dd:mins,...` (cap 10 Min/Tag).
    var freezeBonusDayLedgerCSV: String = ""

    /// When true, in-app Pay buttons require an NFC scan before volume/Face ID confirm.
    /// Shortcuts / URL remain an alternate trigger (e.g. Shortcuts-NFC automation).
    var requireNFCForPayment: Bool = false

    /// Active Zeitvertrag id (empty if none).
    var activeZeitvertragId: String = ""
    /// Outstanding contract penalty minutes (mirrors open breach).
    var zeitvertragPenaltyOwed: Int = 0

    /// Minutes reserved for an in-flight cooling payment (not spendable).
    var reservedMinutes: Int = 0

    /// After a successful pay, block further pays until this unix time.
    var paymentCooldownSeconds: Int = 0
    var paymentCooldownUntil: Double = 0

    /// Adaptive payment lock — escalate waits when paying repeatedly inside a window.
    var adaptivePayLockEnabled: Bool = false
    /// Rolling window (seconds): pays farther apart than this reset the strike.
    var adaptivePayWindowSeconds: Int = 300
    /// Escalation waits in seconds, CSV (1st, 2nd, 3rd…); last value repeats.
    var adaptivePayEscalationCSV: String = "0,120,300,900,1800"
    /// Successful pays counted in the current window.
    var adaptivePayStrikeCount: Int = 0
    /// Unix time of last successful pay (for window reset).
    var adaptivePayLastPayAt: Double = 0
    /// Block further pays until this unix time (adaptive).
    var adaptivePayLockUntil: Double = 0

    // MARK: - Automation: auto-split to savings (0…100 %)

    /// Percent of salary credits moved to savings (0 = off for this source).
    var autoSplitSalaryPercent: Int = 0
    /// Percent of quest credits moved to savings.
    var autoSplitQuestPercent: Int = 0
    /// Percent of Freeze Bonus credits moved to savings.
    var autoSplitFreezePercent: Int = 0

    // MARK: - Automation: daily symbolic time donation

    var autoDonateEnabled: Bool = false
    var autoDonatePaused: Bool = false
    /// `percent` | `fixed`
    var autoDonateMode: String = "fixed"
    var autoDonatePercent: Int = 5
    var autoDonateFixedMinutes: Int = 5
    /// Local hour 0…23 when the daily donate may run.
    var autoDonateHour: Int = 21
    /// Day key of last successful auto-donate (idempotent).
    var autoDonateLastDayKey: String = ""
    /// Lifetime minutes removed by auto-donate.
    var autoDonateLifetimeMinutes: Int = 0

    /// Global change-protection for payout-related settings.
    var globalGuardActive: Bool = false
    var globalGuardUntil: Double = 0
    var globalGuardStartedAt: Double = 0
    var globalGuardDurationSeconds: Int = 0

    /// Seasonal winter atmosphere (owned via shop card `winter`; toggle independent of selected skin).
    var winterThemeOwned: Bool = false
    var winterThemeEnabled: Bool = false

    /// Daily duty streak (all required quests + limit respected).
    var streakEnabled: Bool = true
    /// Current consecutive streak days (after last successful day).
    var streakCount: Int = 0
    /// Quest-day key of last streak-qualifying day.
    var streakLastDayKey: String = ""
    /// Quest-day key already paid for (idempotency).
    var streakLastPaidDayKey: String = ""
    /// Comma-separated quest-day keys of successful streak days (newest last, max 60).
    var streakHistoryCSV: String = ""

    /// Open time-credit: minutes borrowed (principal).
    var creditPrincipalMinutes: Int = 0
    /// Total minutes owed (principal + interest), collected preferentially from credits.
    var creditRepayMinutes: Int = 0
    /// Unix time when the credit was opened.
    var creditOpenedAt: Double = 0
    /// Unix time when repayment is due (typically next calendar day morning).
    var creditDueAt: Double = 0
    /// Chosen repayment window in days when the loan was taken (1…14).
    var creditTermDays: Int = 1
    /// Agreed repay total at loan start (before overdue surcharges).
    var creditBaseRepayMinutes: Int = 0
    /// After ~7 days overdue: daily auto-collection (wallet floor 5 Min).
    var creditEnforcementActive: Bool = false
    /// Last calendar day key when overdue interest was applied.
    var creditLastPenaltyDayKey: String = ""
    /// Last calendar day key when enforcement debit ran.
    var creditLastEnforcementDayKey: String = ""

    init(
        dailyLimitMinutes: Int = 180,
        defaultPayMinutes: Int = 1,
        soundEnabled: Bool = true,
        unlockShortcutName: String = "",
        unlockShortcut5Min: String = "",
        unlockShortcut10Min: String = "",
        lockShortcutName: String = "",
        opensUnlockShortcut: Bool = true,
        postPayDestination: String = "stay",
        showHowStoryOnLaunch: Bool = true,
        debounceSeconds: Int = 3,
        dailySpentMinutes: Int = 0,
        dailySpentDayKey: String = "",
        volumeDoubleWindow: Double = 0.9,
        salaryEnabled: Bool = false,
        salaryAmountMinutes: Int = 60,
        salaryFrequency: String = "weekly",
        salaryLastPaidKey: String = "",
        topUpDisabled: Bool = false,
        topUpLockedUntil: Double = 0,
        limitChangeLockSeconds: Int = 0,
        limitNextChangeAt: Double = 0,
        pendingLimitLockSeconds: Int = -1,
        salaryChangeLockSeconds: Int = 0,
        salaryNextChangeAt: Double = 0,
        pendingSalaryLockSeconds: Int = -1,
        accountFreezeActive: Bool = false,
        accountFreezeUntil: Double = 0,
        accountFreezeReason: String = "",
        accountFreezeStartedAt: Double = 0
    ) {
        self.dailyLimitMinutes = dailyLimitMinutes
        self.defaultPayMinutes = defaultPayMinutes
        self.soundEnabled = soundEnabled
        self.unlockShortcutName = unlockShortcutName
        self.unlockShortcut5Min = unlockShortcut5Min
        self.unlockShortcut10Min = unlockShortcut10Min
        self.lockShortcutName = lockShortcutName
        self.opensUnlockShortcut = opensUnlockShortcut
        self.postPayDestination = postPayDestination
        self.showHowStoryOnLaunch = showHowStoryOnLaunch
        self.debounceSeconds = debounceSeconds
        self.dailySpentMinutes = dailySpentMinutes
        self.dailySpentDayKey = dailySpentDayKey
        self.volumeDoubleWindow = volumeDoubleWindow
        self.salaryEnabled = salaryEnabled
        self.salaryAmountMinutes = salaryAmountMinutes
        self.salaryFrequency = salaryFrequency
        self.salaryLastPaidKey = salaryLastPaidKey
        self.topUpDisabled = topUpDisabled
        self.topUpLockedUntil = topUpLockedUntil
        self.limitChangeLockSeconds = limitChangeLockSeconds
        self.limitNextChangeAt = limitNextChangeAt
        self.pendingLimitLockSeconds = pendingLimitLockSeconds
        self.salaryChangeLockSeconds = salaryChangeLockSeconds
        self.salaryNextChangeAt = salaryNextChangeAt
        self.pendingSalaryLockSeconds = pendingSalaryLockSeconds
        self.accountFreezeActive = accountFreezeActive
        self.accountFreezeUntil = accountFreezeUntil
        self.accountFreezeReason = accountFreezeReason
        self.accountFreezeStartedAt = accountFreezeStartedAt
    }

    var isDailyLimitLocked: Bool {
        limitNextChangeAt > Date().timeIntervalSince1970
    }

    var dailyLimitUnlockDate: Date? {
        guard isDailyLimitLocked else { return nil }
        return Date(timeIntervalSince1970: limitNextChangeAt)
    }

    /// Active spend cap for a calendar day (weekday / weekend split optional).
    func effectiveDailyLimit(on date: Date = Date(), calendar: Calendar = .current) -> Int {
        guard dailyLimitSplitEnabled else { return max(1, dailyLimitMinutes) }
        let weekday = calendar.component(.weekday, from: date) // 1=Sun … 7=Sat
        let isWeekend = weekday == 1 || weekday == 7
        if isWeekend {
            return max(1, dailyLimitWeekendMinutes > 0 ? dailyLimitWeekendMinutes : dailyLimitMinutes)
        }
        return max(1, dailyLimitWeekdayMinutes > 0 ? dailyLimitWeekdayMinutes : dailyLimitMinutes)
    }

    @discardableResult
    func applyPendingLimitLockIfDue() -> Bool {
        guard pendingLimitLockSeconds >= 0 else { return false }
        guard Date().timeIntervalSince1970 >= limitNextChangeAt else { return false }
        limitChangeLockSeconds = pendingLimitLockSeconds
        pendingLimitLockSeconds = -1
        return true
    }

    var isSalaryLocked: Bool {
        salaryNextChangeAt > Date().timeIntervalSince1970
    }

    var salaryUnlockDate: Date? {
        guard isSalaryLocked else { return nil }
        return Date(timeIntervalSince1970: salaryNextChangeAt)
    }

    @discardableResult
    func applyPendingSalaryLockIfDue() -> Bool {
        guard pendingSalaryLockSeconds >= 0 else { return false }
        guard Date().timeIntervalSince1970 >= salaryNextChangeAt else { return false }
        salaryChangeLockSeconds = pendingSalaryLockSeconds
        pendingSalaryLockSeconds = -1
        return true
    }

    var isAccountFrozen: Bool {
        guard accountFreezeActive else { return false }
        if accountFreezeUntil <= 0 { return true }
        return Date().timeIntervalSince1970 < accountFreezeUntil
    }

    /// Detects expired freeze without clearing. Clearing + bonus must go through `PaymentService.settleExpiredAccountFreeze`.
    @discardableResult
    func clearAccountFreezeIfExpired() -> Bool {
        guard accountFreezeActive else { return false }
        guard accountFreezeUntil > 0, Date().timeIntervalSince1970 >= accountFreezeUntil else { return false }
        return true
    }

    /// If freeze ended, clears state and returns (freezeId, startedAt, until) for bonus settlement.
    func settleExpiredFreezeSnapshot() -> (freezeId: String, startedAt: Double, until: Double)? {
        guard accountFreezeActive else { return nil }
        guard accountFreezeUntil > 0, Date().timeIntervalSince1970 >= accountFreezeUntil else { return nil }
        let id = accountFreezeId.isEmpty
            ? "\(Int(accountFreezeStartedAt))-\(Int(accountFreezeUntil))"
            : accountFreezeId
        let start = accountFreezeStartedAt
        let until = accountFreezeUntil
        accountFreezeActive = false
        accountFreezeUntil = 0
        accountFreezeReason = ""
        accountFreezeStartedAt = 0
        accountFreezeId = ""
        return (id, start, until)
    }

    var accountFreezeEndDate: Date? {
        guard isAccountFrozen, accountFreezeUntil > 0 else { return nil }
        return Date(timeIntervalSince1970: accountFreezeUntil)
    }

    var isPaymentCooldownActive: Bool {
        paymentCooldownUntil > Date().timeIntervalSince1970
    }

    var paymentCooldownEndDate: Date? {
        guard isPaymentCooldownActive else { return nil }
        return Date(timeIntervalSince1970: paymentCooldownUntil)
    }

    var isAdaptivePayLockActive: Bool {
        adaptivePayLockEnabled && adaptivePayLockUntil > Date().timeIntervalSince1970
    }

    var adaptivePayLockEndDate: Date? {
        guard isAdaptivePayLockActive else { return nil }
        return Date(timeIntervalSince1970: adaptivePayLockUntil)
    }

    /// Earliest moment when either fixed cooldown or adaptive lock still blocks.
    var effectivePayLockEndDate: Date? {
        let dates = [paymentCooldownEndDate, adaptivePayLockEndDate].compactMap { $0 }
        return dates.max()
    }

    /// Clears expired cooldown. Returns true if cleared.
    @discardableResult
    func clearPaymentCooldownIfExpired() -> Bool {
        guard paymentCooldownUntil > 0, Date().timeIntervalSince1970 >= paymentCooldownUntil else { return false }
        paymentCooldownUntil = 0
        return true
    }

    var isGlobalGuardActive: Bool {
        guard globalGuardActive else { return false }
        let now = Date().timeIntervalSince1970
        // Clock rolled back → keep locked.
        if globalGuardStartedAt > 0, now + 2 < globalGuardStartedAt { return true }
        if globalGuardUntil > 0, now < globalGuardUntil { return true }
        // Duration still outstanding even if until was tampered.
        if globalGuardDurationSeconds > 0, globalGuardStartedAt > 0 {
            if now - globalGuardStartedAt < Double(globalGuardDurationSeconds) { return true }
        }
        return false
    }

    var globalGuardEndDate: Date? {
        guard isGlobalGuardActive, globalGuardUntil > 0 else { return nil }
        return Date(timeIntervalSince1970: globalGuardUntil)
    }

    /// Clears expired global guard. Returns true if cleared.
    @discardableResult
    func clearGlobalGuardIfExpired() -> Bool {
        guard globalGuardActive else { return false }
        guard !isGlobalGuardActive else { return false }
        globalGuardActive = false
        globalGuardUntil = 0
        globalGuardStartedAt = 0
        globalGuardDurationSeconds = 0
        return true
    }

    var isTopUpLocked: Bool {
        guard topUpDisabled else { return false }
        if topUpLockedUntil <= 0 { return true }
        return Date().timeIntervalSince1970 < topUpLockedUntil
    }

    var topUpUnlockDate: Date? {
        guard topUpDisabled, topUpLockedUntil > 0 else { return nil }
        return Date(timeIntervalSince1970: topUpLockedUntil)
    }

    func unlockShortcut(forMinutes minutes: Int) -> String {
        switch minutes {
        case 5: return unlockShortcut5Min
        case 10: return unlockShortcut10Min
        default: return unlockShortcutName
        }
    }
}

// MARK: - Daily Quests

enum GoalRewardMode: String, CaseIterable, Identifiable, Codable {
    case perTask
    case allRequired
    case minimumCount

    var id: String { rawValue }

    var title: String {
        switch self {
        case .perTask: return "Belohnung pro Quest"
        case .allRequired: return "Alle fertig"
        case .minimumCount: return "Ab X Stück"
        }
    }

    var subtitle: String {
        switch self {
        case .perTask:
            return "Jede Quest bringt sofort ihre eigenen Minuten, sobald du sie abhakst. Die Gruppenbelohnung wird nicht genutzt."
        case .allRequired:
            return "Erst wenn alle Pflicht-Quests der Gruppe erledigt sind, gibt es einmal die Gruppenbelohnung. Optionale Quests zählen nicht dazu."
        case .minimumCount:
            return "Sobald du die eingestellte Anzahl Quests erledigt hast (egal welche), gibt es einmal die Gruppenbelohnung."
        }
    }
}

enum GoalCompletionKind: String, Codable {
    case task
    case group
}

@Model
final class GoalGroup {
    @Attribute(.unique) var id: UUID
    var title: String
    var sortOrder: Int
    var isEnabled: Bool
    /// `perTask` | `allRequired` | `minimumCount`
    var rewardMode: String
    var groupRewardMinutes: Int
    var requiredCount: Int
    /// Bitmask Sun=1 … Sat=64; 127 = every day.
    var weekdayMask: Int
    var createdAt: Date

    init(
        id: UUID = UUID(),
        title: String,
        sortOrder: Int = 0,
        isEnabled: Bool = true,
        rewardMode: GoalRewardMode = .perTask,
        groupRewardMinutes: Int = 20,
        requiredCount: Int = 3,
        weekdayMask: Int = 127,
        createdAt: Date = .now
    ) {
        self.id = id
        self.title = title
        self.sortOrder = sortOrder
        self.isEnabled = isEnabled
        self.rewardMode = rewardMode.rawValue
        self.groupRewardMinutes = groupRewardMinutes
        self.requiredCount = requiredCount
        self.weekdayMask = weekdayMask
        self.createdAt = createdAt
    }

    var rewardModeValue: GoalRewardMode {
        GoalRewardMode(rawValue: rewardMode) ?? .perTask
    }

    func isActive(on date: Date = .now, calendar: Calendar = .current) -> Bool {
        guard isEnabled else { return false }
        let weekday = calendar.component(.weekday, from: date) // 1=Sun … 7=Sat
        let bit = 1 << (weekday - 1)
        return (weekdayMask & bit) != 0
    }
}

@Model
final class DailyGoal {
    @Attribute(.unique) var id: UUID
    var groupId: UUID
    var title: String
    var detail: String
    var iconSF: String
    var rewardMinutes: Int
    /// For group mode `.allRequired`: optional quests don't block the group reward.
    var isOptional: Bool
    var isEnabled: Bool
    var sortOrder: Int
    var createdAt: Date
    /// Must be done today before any payout / debit is allowed.
    var isPaymentGate: Bool = false
    /// CSV of minute-of-day reminders (e.g. "720,1320" = 12:00 and 22:00).
    var reminderMinutesCSV: String = ""

    init(
        id: UUID = UUID(),
        groupId: UUID,
        title: String,
        detail: String = "",
        iconSF: String = "checkmark.circle",
        rewardMinutes: Int = 5,
        isOptional: Bool = false,
        isEnabled: Bool = true,
        sortOrder: Int = 0,
        createdAt: Date = .now,
        isPaymentGate: Bool = false,
        reminderMinutesCSV: String = ""
    ) {
        self.id = id
        self.groupId = groupId
        self.title = title
        self.detail = detail
        self.iconSF = iconSF
        self.rewardMinutes = min(60, max(1, rewardMinutes))
        self.isOptional = isOptional
        self.isEnabled = isEnabled
        self.sortOrder = sortOrder
        self.createdAt = createdAt
        self.isPaymentGate = isPaymentGate
        self.reminderMinutesCSV = reminderMinutesCSV
    }

    var reminderMinutesOfDay: [Int] {
        get {
            reminderMinutesCSV
                .split(separator: ",")
                .compactMap { Int($0.trimmingCharacters(in: .whitespaces)) }
                .map { min(23 * 60 + 59, max(0, $0)) }
                .sorted()
        }
        set {
            let unique = Array(Set(newValue.map { min(23 * 60 + 59, max(0, $0)) })).sorted()
            reminderMinutesCSV = unique.map(String.init).joined(separator: ",")
        }
    }
}

@Model
final class GoalCompletion {
    @Attribute(.unique) var id: UUID
    /// Unique payout key: day|group|kind|goal
    @Attribute(.unique) var payoutKey: String
    var dayKey: String
    var groupId: UUID
    var goalId: UUID?
    var kind: String
    var minutesAwarded: Int
    var ledgerTxId: UUID?
    var createdAt: Date

    init(
        id: UUID = UUID(),
        payoutKey: String,
        dayKey: String,
        groupId: UUID,
        goalId: UUID? = nil,
        kind: GoalCompletionKind,
        minutesAwarded: Int,
        ledgerTxId: UUID? = nil,
        createdAt: Date = .now
    ) {
        self.id = id
        self.payoutKey = payoutKey
        self.dayKey = dayKey
        self.groupId = groupId
        self.goalId = goalId
        self.kind = kind.rawValue
        self.minutesAwarded = minutesAwarded
        self.ledgerTxId = ledgerTxId
        self.createdAt = createdAt
    }

    var kindValue: GoalCompletionKind {
        GoalCompletionKind(rawValue: kind) ?? .task
    }

    static func taskKey(day: String, groupId: UUID, goalId: UUID) -> String {
        "\(day)|\(groupId.uuidString)|task|\(goalId.uuidString)"
    }

    static func groupKey(day: String, groupId: UUID) -> String {
        "\(day)|\(groupId.uuidString)|group|"
    }
}

@Model
final class RuleChangeLog {
    @Attribute(.unique) var id: UUID
    var summary: String
    var createdAt: Date

    init(id: UUID = UUID(), summary: String, createdAt: Date = .now) {
        self.id = id
        self.summary = summary
        self.createdAt = createdAt
    }
}

@Model
final class LimitChangeLog {
    @Attribute(.unique) var id: UUID
    var summary: String
    var createdAt: Date

    init(id: UUID = UUID(), summary: String, createdAt: Date = .now) {
        self.id = id
        self.summary = summary
        self.createdAt = createdAt
    }
}

enum LimitLockPreset: CaseIterable, Identifiable {
    case none, h1, h2, h4, h8, h12, h24, h48, d7, custom

    var id: String { label }

    var seconds: Int {
        switch self {
        case .none: return 0
        case .h1: return 3600
        case .h2: return 2 * 3600
        case .h4: return 4 * 3600
        case .h8: return 8 * 3600
        case .h12: return 12 * 3600
        case .h24: return 24 * 3600
        case .h48: return 48 * 3600
        case .d7: return 7 * 24 * 3600
        case .custom: return -1
        }
    }

    var label: String {
        switch self {
        case .none: return "Keine Sperre"
        case .h1: return "1 Stunde"
        case .h2: return "2 Stunden"
        case .h4: return "4 Stunden"
        case .h8: return "8 Stunden"
        case .h12: return "12 Stunden"
        case .h24: return "24 Stunden"
        case .h48: return "48 Stunden"
        case .d7: return "7 Tage"
        case .custom: return "Eigene Dauer"
        }
    }

    static func matching(seconds: Int) -> LimitLockPreset {
        allCases.first(where: { $0.seconds == seconds && $0 != .custom }) ?? (seconds == 0 ? .none : .custom)
    }
}
