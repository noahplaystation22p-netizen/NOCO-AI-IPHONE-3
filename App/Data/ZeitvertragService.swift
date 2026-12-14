import Foundation
import SwiftData

/// Self-commitment contracts: apply rules, lock settings, reward / breach / enforce.
@MainActor
enum ZeitvertragService {
    static let minDaysForReward = 3
    static let successCooldownDays = 7
    static let penaltyWalletFloor = 5
    static let contractScheduleIdPrefix = "zeitvertrag-schedule-"

    // MARK: - Economics

    /// Rough severity 0…1 from rule *values* (harder commitments → higher).
    static func severityScore(for contract: Zeitvertrag, days: Int) -> Double {
        var pts = 0.0
        let d = max(1, min(90, days))
        pts += Double(d) / 30.0 * 1.4 // longer = harder

        if contract.ruleDailyLimit {
            // Stricter (lower) daily cap scores higher.
            let lim = Double(min(300, max(1, contract.dailyLimitMinutes)))
            pts += max(0, (180.0 - lim) / 180.0) * 2.2
        }
        if contract.ruleMinEarnDaily {
            pts += min(2.4, Double(max(1, contract.minEarnDailyMinutes)) / 40.0 * 2.4)
        }
        if contract.ruleMinQuestsDaily {
            pts += min(2.2, Double(max(1, contract.minQuestsDaily)) / 6.0 * 2.2)
        }
        if contract.rulePaymentCooldown {
            // Longer pause after pay = harder (1s still counts a little).
            let sec = Double(max(1, contract.paymentCooldownSeconds))
            pts += min(2.6, log2(1.0 + sec / 15.0) / 6.0 * 2.6)
        }
        if contract.ruleAdaptiveLock { pts += 1.1 }
        if contract.ruleFreezeCooling { pts += 0.9 }
        if contract.ruleSchedule {
            let start = min(23, max(0, contract.scheduleStartHour))
            let end = min(23, max(0, contract.scheduleEndHour))
            let hours = end > start ? (end - start) : (end == start ? 24 : (24 - start + end))
            pts += min(1.8, Double(hours) / 12.0 * 1.8)
        }
        if contract.ruleAutoDonate {
            pts += min(1.6, Double(max(1, contract.autoDonateFixedMinutes)) / 20.0 * 1.6)
        }
        if contract.ruleAutoSplit {
            let avg = Double(
                contract.autoSplitSalaryPercent + contract.autoSplitQuestPercent + contract.autoSplitFreezePercent
            ) / 3.0
            pts += min(1.4, avg / 100.0 * 1.4)
        }
        if contract.ruleSalaryOverride {
            // Higher locked salary = more temptation / more to lose → harder.
            pts += min(2.0, Double(max(5, contract.salaryAmountMinutes)) / 200.0 * 2.0)
        }
        if contract.ruleDailyFreezeMinutes {
            pts += min(1.5, Double(max(5, contract.dailyFreezeMinutes)) / 90.0 * 1.5)
        }

        // Cap around a “full hard” build (~16 pts).
        return min(1.0, pts / 16.0)
    }

    static func previewEconomics(days: Int, enabledRules: Int) -> ZeitvertragEconomics {
        // Legacy path (templates / count-only): map rule count into a mild severity.
        let severity = min(1.0, Double(max(0, enabledRules)) / 8.0)
        return economics(days: days, severity: severity)
    }

    static func previewEconomics(for contract: Zeitvertrag, days: Int) -> ZeitvertragEconomics {
        economics(days: days, severity: severityScore(for: contract, days: days))
    }

    private static func economics(days: Int, severity: Double) -> ZeitvertragEconomics {
        let d = max(1, min(90, days))
        let sev = min(1.0, max(0.0, severity))
        // Entry scales with days; tough builds pay a bit more up front.
        let entry = max(10, 5 + d * 2 + Int((sev * Double(d)).rounded()))
        let eligible = d >= minDaysForReward
        // Harder → clearly higher reward (about 1.35× … 2.6× entry).
        let rewardMult = 1.35 + sev * 1.25
        let reward = eligible ? Int((Double(entry) * rewardMult).rounded()) : 0
        // Penalty always above reward (or entry when no reward).
        let penaltyMult = 1.45 + sev * 0.55 // ~1.45 … 2.0
        let basis = eligible ? max(reward, entry) : max(entry, 20)
        let penalty = max(basis + 8, Int((Double(basis) * penaltyMult).rounded()))
        return ZeitvertragEconomics(
            days: d,
            entryFee: entry,
            rewardMinutes: reward,
            penaltyMinutes: penalty,
            eligibleForReward: eligible
        )
    }

    // MARK: - Queries

    static func activeContract(in context: ModelContext) -> Zeitvertrag? {
        let all = (try? context.fetch(FetchDescriptor<Zeitvertrag>())) ?? []
        return all.first { $0.status == .active }
    }

    static func openPenaltyContract(in context: ModelContext) -> Zeitvertrag? {
        let all = (try? context.fetch(FetchDescriptor<Zeitvertrag>())) ?? []
        return all.first { $0.penaltyOwed > 0 }
    }

    static func recentContracts(in context: ModelContext, limit: Int = 20) -> [Zeitvertrag] {
        let all = (try? context.fetch(FetchDescriptor<Zeitvertrag>(sortBy: [SortDescriptor(\.createdAt, order: .reverse)]))) ?? []
        return Array(all.prefix(limit))
    }

    static func lastSuccessfulCompletion(in context: ModelContext) -> Date? {
        let all = (try? context.fetch(FetchDescriptor<Zeitvertrag>())) ?? []
        return all
            .filter { $0.status == .completed && $0.rewardMinutes > 0 }
            .compactMap(\.endDate)
            .max()
    }

    static func canStartNewContract(in context: ModelContext) -> (ok: Bool, message: String) {
        if activeContract(in: context) != nil {
            return (false, "Es läuft bereits ein Zeitvertrag")
        }
        if let owed = openPenaltyContract(in: context), owed.penaltyOwed > 0 {
            return (false, "Zuerst Vertragsstrafe begleichen (\(owed.penaltyOwed) Min)")
        }
        if let last = lastSuccessfulCompletion(in: context) {
            let cool = last.addingTimeInterval(Double(successCooldownDays) * 86_400)
            if Date() < cool {
                return (false, "Nächster Erfolgs-Vertrag erst ab \(cool.formatted(date: .abbreviated, time: .omitted))")
            }
        }
        return (true, "")
    }

    // MARK: - Lock helpers

    /// Active contract, or breached/cancelled contract while penalty is still owed.
    static func lockingContract(in context: ModelContext) -> Zeitvertrag? {
        if let active = activeContract(in: context) { return active }
        if let owed = openPenaltyContract(in: context), owed.penaltyOwed > 0 || owed.penaltyEnforcementActive {
            return owed
        }
        return nil
    }

    static func isSettingLocked(_ key: ZeitvertragLockKey, in context: ModelContext) -> String? {
        guard let c = lockingContract(in: context) else { return nil }
        let locked: Bool
        switch key {
        case .dailyLimit: locked = c.ruleDailyLimit
        case .paymentCooldown: locked = c.rulePaymentCooldown
        case .adaptiveLock: locked = c.ruleAdaptiveLock
        case .cooling: locked = c.ruleFreezeCooling
        case .schedule: locked = c.ruleSchedule
        case .autoDonate: locked = c.ruleAutoDonate
        case .autoSplit: locked = c.ruleAutoSplit
        case .salary: locked = c.ruleSalaryOverride
        }
        guard locked else { return nil }
        return c.status == .active ? "vom Vertrag gedeckt" : "Strafe offen — vom Vertrag gedeckt"
    }

    static func assertAllowsEdit(_ key: ZeitvertragLockKey, in context: ModelContext) -> (ok: Bool, message: String) {
        if let msg = isSettingLocked(key, in: context) {
            return (false, msg)
        }
        return (true, "")
    }

    // MARK: - Templates

    static func applyTemplate(_ template: ZeitvertragTemplate, to contract: Zeitvertrag) {
        contract.templateId = template.rawValue
        contract.title = template.title
        // Reset flags
        contract.ruleDailyLimit = false
        contract.ruleMinEarnDaily = false
        contract.ruleMinQuestsDaily = false
        contract.rulePaymentCooldown = false
        contract.ruleAdaptiveLock = false
        contract.ruleFreezeCooling = false
        contract.ruleSchedule = false
        contract.ruleAutoDonate = false
        contract.ruleAutoSplit = false
        contract.ruleSalaryOverride = false
        contract.ruleDailyFreezeMinutes = false

        switch template {
        case .weekFocus:
            contract.ruleDailyLimit = true
            contract.dailyLimitMinutes = 30
            contract.rulePaymentCooldown = true
            contract.paymentCooldownSeconds = 60
            contract.ruleMinQuestsDaily = true
            contract.minQuestsDaily = 2
        case .learning:
            contract.ruleDailyLimit = true
            contract.dailyLimitMinutes = 20
            contract.ruleSchedule = true
            contract.scheduleStartHour = 8
            contract.scheduleEndHour = 16
            contract.ruleMinQuestsDaily = true
            contract.minQuestsDaily = 3
            contract.ruleMinEarnDaily = true
            contract.minEarnDailyMinutes = 15
            contract.ruleFreezeCooling = true
        case .month:
            contract.ruleDailyLimit = true
            contract.dailyLimitMinutes = 25
            contract.rulePaymentCooldown = true
            contract.paymentCooldownSeconds = 120
            contract.ruleAdaptiveLock = true
            contract.ruleMinQuestsDaily = true
            contract.minQuestsDaily = 2
            contract.ruleMinEarnDaily = true
            contract.minEarnDailyMinutes = 10
            contract.ruleAutoDonate = true
            contract.autoDonateMode = "fixed"
            contract.autoDonateFixedMinutes = 5
            contract.autoDonateHour = 21
            contract.ruleAutoSplit = true
            contract.autoSplitSalaryPercent = 50
            contract.autoSplitQuestPercent = 25
            contract.autoSplitFreezePercent = 100
            contract.ruleSchedule = true
            contract.scheduleStartHour = 18
            contract.scheduleEndHour = 21
        case .custom:
            break
        }
    }

    // MARK: - Start

    @discardableResult
    static func start(
        contract: Zeitvertrag,
        days: Int,
        signedName: String,
        in context: ModelContext
    ) -> (ok: Bool, message: String) {
        let gate = canStartNewContract(in: context)
        if !gate.ok { return gate }

        let econ = previewEconomics(for: contract, days: days)
        let bal = PaymentService.shared.balance(in: context)
        guard bal >= econ.entryFee else {
            return (false, "Einsatz \(econ.entryFee) Min nötig (hast \(bal))")
        }

        let name = signedName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard name.count >= 2 else { return (false, "Unterschrift fehlt") }

        // Snapshot before mutate
        contract.settingsSnapshotJSON = encodeSnapshot(captureSnapshot(in: context))

        let feeResult = PaymentService.shared.clawback(
            amountMinutes: econ.entryFee,
            note: "Zeitvertrag Einsatz \(econ.entryFee) Min",
            in: context
        )
        guard feeResult.success, feeResult.amountMinutes >= econ.entryFee else {
            return (false, feeResult.message)
        }

        let now = Date().timeIntervalSince1970
        contract.entryFee = econ.entryFee
        contract.rewardMinutes = econ.rewardMinutes
        contract.penaltyMinutes = econ.penaltyMinutes
        contract.penaltyOwed = 0
        contract.penaltyEnforcementActive = false
        contract.signedName = String(name.prefix(40))
        contract.startedAt = now
        contract.endsAt = now + Double(econ.days) * 86_400
        contract.status = .active
        contract.fulfilledDayKeysCSV = ""
        contract.lastEvaluatedDayKey = ""

        applyRules(contract, in: context)

        let settings = PaymentService.shared.settings(in: context)
        settings.activeZeitvertragId = contract.id.uuidString
        settings.zeitvertragPenaltyOwed = 0
        try? context.save()

        TimepayNotifier.rescheduleZeitvertragReminders(for: contract)
        context.insert(LimitChangeLog(summary: "Zeitvertrag gestartet: \(contract.title) · \(econ.days) Tage"))
        try? context.save()

        return (true, "Vertrag aktiv · Einsatz −\(econ.entryFee) Min")
    }

    // MARK: - Cancel / Breach / Settle

    @discardableResult
    static func cancel(in context: ModelContext) -> (ok: Bool, message: String) {
        guard let c = activeContract(in: context) else {
            return (false, "Kein aktiver Vertrag")
        }
        return breach(c, reason: "Gekündigt", status: .cancelled, in: context)
    }

    @discardableResult
    static func breach(
        _ contract: Zeitvertrag,
        reason: String,
        status: ZeitvertragStatus = .breached,
        in context: ModelContext
    ) -> (ok: Bool, message: String) {
        guard contract.status == .active else { return (false, "Vertrag nicht aktiv") }
        contract.status = status
        contract.penaltyOwed = max(contract.penaltyMinutes, contract.penaltyOwed)
        contract.penaltyEnforcementActive = contract.penaltyOwed > 0
        // Keep applied rules hard until penalty cleared (locks via openPenaltyContract).
        let settings = PaymentService.shared.settings(in: context)
        settings.activeZeitvertragId = ""
        settings.zeitvertragPenaltyOwed = contract.penaltyOwed
        try? context.save()
        TimepayNotifier.cancelZeitvertragReminders(for: contract.id)
        context.insert(LimitChangeLog(summary: "Zeitvertrag Bruch: \(reason) · Strafe \(contract.penaltyOwed) Min"))
        try? context.save()
        _ = processPenalty(in: context)
        return (true, "Vertrag gebrochen — Strafe \(contract.penaltyOwed) Min")
    }

    @discardableResult
    static func settleIfExpired(in context: ModelContext) -> String? {
        guard let c = activeContract(in: context), c.endsAt > 0 else { return nil }
        guard Date().timeIntervalSince1970 >= c.endsAt else { return nil }

        // Enforce all finished days before paying out (never reward on a skipped miss).
        evaluatePendingDays(in: context)
        guard c.status == .active else { return "Vertrag beendet mit Bruch" }

        let endKey = QuestDay.key(in: context, date: Date(timeIntervalSince1970: c.endsAt))
        let today = QuestDay.key(in: context)
        // End day still in progress (ends mid-day): waive incomplete duties for that day.
        // If the end day already rolled over, treat it as a normal past day.
        if endKey != today {
            _ = evaluatePastDay(c, dayKey: endKey, in: context)
            guard c.status == .active else { return "Vertrag beendet mit Bruch" }
        }

        c.status = .completed
        let reward = c.rewardMinutes
        if reward > 0 {
            _ = PaymentService.shared.credit(
                amountMinutes: reward,
                note: "Zeitvertrag Belohnung +\(reward) Min",
                in: context
            )
        }
        restoreSnapshot(c.settingsSnapshotJSON, in: context)
        removeContractSchedule(contractId: c.id, in: context)

        let settings = PaymentService.shared.settings(in: context)
        settings.activeZeitvertragId = ""
        try? context.save()
        TimepayNotifier.cancelZeitvertragReminders(for: c.id)
        context.insert(LimitChangeLog(summary: "Zeitvertrag erfüllt · +\(reward) Min"))
        try? context.save()
        return reward > 0 ? "Vertrag erfüllt · +\(reward) Min" : "Vertrag erfüllt"
    }

    @discardableResult
    static func processPenalty(in context: ModelContext) -> Int {
        guard let c = openPenaltyContract(in: context), c.penaltyOwed > 0 else { return 0 }
        guard let wallet = try? context.fetch(FetchDescriptor<WalletState>()).first else { return 0 }
        let available = max(0, wallet.balanceMinutes - penaltyWalletFloor)
        let take = min(c.penaltyOwed, available)
        guard take > 0 else {
            c.penaltyEnforcementActive = true
            try? context.save()
            return 0
        }
        let result = PaymentService.shared.clawback(
            amountMinutes: take,
            note: "Zeitvertrag Strafe (\(take) Min)",
            in: context
        )
        guard result.success else { return 0 }
        c.penaltyOwed = max(0, c.penaltyOwed - take)
        if c.penaltyOwed == 0 {
            c.penaltyEnforcementActive = false
            restoreSnapshot(c.settingsSnapshotJSON, in: context)
            removeContractSchedule(contractId: c.id, in: context)
        }
        PaymentService.shared.settings(in: context).zeitvertragPenaltyOwed = c.penaltyOwed
        try? context.save()
        return take
    }

    // MARK: - Daily evaluate

    @discardableResult
    static func evaluateDaily(in context: ModelContext, forceDayKey: String? = nil) -> String? {
        guard let c = activeContract(in: context) else { return nil }
        let day = forceDayKey ?? QuestDay.key(in: context)
        let current = QuestDay.key(in: context)
        // Same-day grace: never breach mid-day — only mark if already met.
        if day == current {
            if dailyDutiesMet(c, dayKey: day, in: context) {
                var keys = c.fulfilledDayKeys
                if !keys.contains(day) {
                    keys.append(day)
                    c.fulfilledDayKeys = keys
                    try? context.save()
                }
            }
            if c.ruleDailyFreezeMinutes, c.dailyFreezeMinutes > 0 {
                applyDailyFreezeIfNeeded(minutes: c.dailyFreezeMinutes, dayKey: day, in: context)
            }
            return nil
        }
        return evaluatePastDay(c, dayKey: day, in: context)
    }

    /// Evaluate one finished quest-day (soft thresholds on contract start day).
    @discardableResult
    static func evaluatePastDay(_ c: Zeitvertrag, dayKey: String, in context: ModelContext) -> String? {
        guard c.status == .active else { return nil }
        if c.lastEvaluatedDayKey == dayKey { return nil }
        if c.fulfilledDayKeys.contains(dayKey) {
            c.lastEvaluatedDayKey = dayKey
            try? context.save()
            return nil
        }

        let hasDuties = c.ruleMinEarnDaily || c.ruleMinQuestsDaily || c.ruleAutoDonate
        if hasDuties, !dailyDutiesMet(c, dayKey: dayKey, in: context) {
            return breach(c, reason: "Pflichten nicht erfüllt (\(dayKey))", in: context).message
        }
        if hasDuties {
            var keys = c.fulfilledDayKeys
            if !keys.contains(dayKey) {
                keys.append(dayKey)
                c.fulfilledDayKeys = keys
            }
        }
        c.lastEvaluatedDayKey = dayKey
        try? context.save()
        return nil
    }

    /// Walk every finished quest-day from contract start through yesterday.
    static func evaluatePendingDays(in context: ModelContext) {
        guard let c = activeContract(in: context), c.startedAt > 0 else { return }
        let today = QuestDay.key(in: context)
        let start = Date(timeIntervalSince1970: c.startedAt)
        guard let yesterday = Calendar.current.date(byAdding: .day, value: -1, to: Date()) else { return }
        let keys = questDayKeys(from: start, through: yesterday, in: context)
            .filter { $0 < today }
        for key in keys {
            guard c.status == .active else { return }
            if !c.lastEvaluatedDayKey.isEmpty, key <= c.lastEvaluatedDayKey { continue }
            _ = evaluatePastDay(c, dayKey: key, in: context)
        }
    }

    /// Call on app open: backfill duties → settle expiry → penalty → today mark.
    static func processOnLaunch(in context: ModelContext) {
        evaluatePendingDays(in: context)
        _ = settleIfExpired(in: context)
        _ = processPenalty(in: context)
        if let c = activeContract(in: context) {
            _ = evaluateDaily(in: context)
            TimepayNotifier.rescheduleZeitvertragReminders(for: c)
        }
    }

    private static func questDayKeys(from start: Date, through end: Date, in context: ModelContext) -> [String] {
        let reset = PaymentService.shared.settings(in: context).questDayResetHour
        var keys: [String] = []
        var cursor = AppDayClock.logicalDayStart(for: start, resetHour: reset)
        let endStart = AppDayClock.logicalDayStart(for: end, resetHour: reset)
        var guardCount = 0
        while cursor <= endStart, guardCount < 120 {
            keys.append(AppDayClock.dayKey(for: cursor, resetHour: reset))
            guard let next = Calendar.current.date(byAdding: .day, value: 1, to: cursor) else { break }
            cursor = next
            guardCount += 1
        }
        return keys
    }

    static func dailyDutiesMet(_ c: Zeitvertrag, dayKey: String, in context: ModelContext) -> Bool {
        let softStart = isContractStartDay(c, dayKey: dayKey, in: context)
        if c.ruleMinQuestsDaily {
            let completions = QuestRewardEngine.shared.completions(dayKey: dayKey, in: context)
            let tasks = completions.filter { $0.kindValue == .task }.count
            let need = softStart
                ? max(1, (max(1, c.minQuestsDaily) + 1) / 2)
                : max(1, c.minQuestsDaily)
            if tasks < need { return false }
        }
        if c.ruleMinEarnDaily {
            let earned = earnedMinutes(on: dayKey, in: context)
            let need = softStart
                ? max(1, (max(1, c.minEarnDailyMinutes) + 1) / 2)
                : max(1, c.minEarnDailyMinutes)
            if earned < need { return false }
        }
        if c.ruleAutoDonate {
            let donated = recentDonateOnDay(dayKey, in: context)
            let need: Int
            if c.autoDonateMode == "percent" {
                need = 1 // at least some auto donate recorded
            } else {
                let full = max(1, c.autoDonateFixedMinutes)
                need = softStart ? max(1, (full + 1) / 2) : full
            }
            if donated < need { return false }
        }
        return true
    }

    /// First quest-day of the contract gets half-strength earn/quest/donate duties.
    static func isContractStartDay(_ c: Zeitvertrag, dayKey: String, in context: ModelContext) -> Bool {
        guard c.startedAt > 0 else { return false }
        let start = Date(timeIntervalSince1970: c.startedAt)
        return QuestDay.key(in: context, date: start) == dayKey
    }

    private static func earnedMinutes(on dayKey: String, in context: ModelContext) -> Int {
        let txs = PaymentService.shared.recentTransactions(in: context, limit: 300)
        let hour = PaymentService.shared.settings(in: context).questDayResetHour
        return txs
            .filter { $0.kindValue == .credit && $0.statusValue == .posted }
            .filter { AppDayClock.dayKey(for: $0.createdAt, resetHour: hour) == dayKey }
            .filter { tx in
                let n = tx.note ?? ""
                return n.hasPrefix("Quest") || n.hasPrefix("Gehalt") || n.hasPrefix("Freeze Bonus") || n.hasPrefix("Streak")
            }
            .reduce(0) { $0 + $1.amountMinutes }
    }

    private static func recentDonateOnDay(_ dayKey: String, in context: ModelContext) -> Int {
        let hour = PaymentService.shared.settings(in: context).questDayResetHour
        return PaymentService.shared.recentTransactions(in: context, limit: 200)
            .filter { $0.kindValue == .debit && ($0.note ?? "").hasPrefix("Zeitspende") }
            .filter { AppDayClock.dayKey(for: $0.createdAt, resetHour: hour) == dayKey }
            .reduce(0) { $0 + $1.amountMinutes }
    }

    // MARK: - Apply / restore

    private static func applyRules(_ c: Zeitvertrag, in context: ModelContext) {
        let s = PaymentService.shared.settings(in: context)
        if c.ruleDailyLimit {
            let lim = max(1, c.dailyLimitMinutes)
            // Contract cap must win even if weekday/weekend split was on.
            s.dailyLimitSplitEnabled = false
            s.dailyLimitMinutes = lim
            s.dailyLimitWeekdayMinutes = lim
            s.dailyLimitWeekendMinutes = lim
        }
        if c.rulePaymentCooldown {
            s.paymentCooldownSeconds = max(0, c.paymentCooldownSeconds)
        }
        if c.ruleAdaptiveLock {
            s.adaptivePayLockEnabled = true
            s.adaptivePayWindowSeconds = AdaptivePayLock.clampWindow(c.adaptiveWindowSeconds)
            s.adaptivePayEscalationCSV = AdaptivePayLock.encodeSteps(
                AdaptivePayLock.parseSteps(c.adaptiveEscalationCSV)
            )
        }
        if c.ruleAutoDonate {
            s.autoDonateEnabled = true
            s.autoDonatePaused = false
            s.autoDonateMode = c.autoDonateMode == "percent" ? "percent" : "fixed"
            s.autoDonatePercent = TimepayAutomation.clampPercent(c.autoDonatePercent)
            s.autoDonateFixedMinutes = max(1, c.autoDonateFixedMinutes)
            s.autoDonateHour = min(23, max(0, c.autoDonateHour))
        }
        if c.ruleAutoSplit {
            s.autoSplitSalaryPercent = TimepayAutomation.clampPercent(c.autoSplitSalaryPercent)
            s.autoSplitQuestPercent = TimepayAutomation.clampPercent(c.autoSplitQuestPercent)
            s.autoSplitFreezePercent = TimepayAutomation.clampPercent(c.autoSplitFreezePercent)
        }
        if c.ruleSalaryOverride {
            s.salaryEnabled = true
            s.salaryAmountMinutes = max(5, c.salaryAmountMinutes)
            s.salaryFrequency = ["daily", "weekly", "monthly"].contains(c.salaryFrequency) ? c.salaryFrequency : "weekly"
        }
        if c.ruleSchedule {
            upsertContractSchedule(c, in: context)
        }
        try? context.save()
    }

    private static func scheduleTitle(for contractId: UUID, title: String) -> String {
        "Zeitvertrag[\(contractId.uuidString)] \(title)"
    }

    private static func upsertContractSchedule(_ c: Zeitvertrag, in context: ModelContext) {
        removeContractSchedule(contractId: c.id, in: context)
        let start = min(23, max(0, c.scheduleStartHour)) * 60
        var end = min(23, max(0, c.scheduleEndHour)) * 60
        // Allow overnight (end < start). Only equal hours → +60 min.
        if end == start { end = min(1439, start + 60) }
        let schedule = FreezeSchedule(
            title: scheduleTitle(for: c.id, title: c.title),
            weekdayMask: 127,
            startMinutes: start,
            endMinutes: end,
            isEnabled: true
        )
        context.insert(schedule)
        try? context.save()
    }

    private static func removeContractSchedule(contractId: UUID, in context: ModelContext) {
        let marker = "[\(contractId.uuidString)]"
        let all = (try? context.fetch(FetchDescriptor<FreezeSchedule>())) ?? []
        for s in all {
            let title = s.title
            let matchesId = title.contains(marker)
            let legacy = title.hasPrefix("Zeitvertrag ") && !title.contains("[")
            if matchesId || legacy {
                context.delete(s)
            }
        }
        try? context.save()
    }

    private static func applyDailyFreezeIfNeeded(minutes: Int, dayKey: String, in context: ModelContext) {
        // v1: remind via log only — auto-starting irreversible freeze without a gate is too aggressive.
        let marker = "Zeitvertrag Tages-Freeze \(minutes) Min · \(dayKey)"
        let logs = (try? context.fetch(FetchDescriptor<LimitChangeLog>())) ?? []
        if logs.contains(where: { $0.summary == marker }) { return }
        context.insert(LimitChangeLog(summary: marker))
        try? context.save()
    }

    private static func captureSnapshot(in context: ModelContext) -> ZeitvertragSettingsSnapshot {
        let s = PaymentService.shared.settings(in: context)
        let cooling = ((try? context.fetch(FetchDescriptor<CoolingRule>())) ?? [])
            .map { "\($0.amountMinutes):\($0.waitSeconds)" }
            .joined(separator: ",")
        return ZeitvertragSettingsSnapshot(
            dailyLimitMinutes: s.dailyLimitMinutes,
            dailyLimitSplitEnabled: s.dailyLimitSplitEnabled,
            dailyLimitWeekdayMinutes: s.dailyLimitWeekdayMinutes,
            dailyLimitWeekendMinutes: s.dailyLimitWeekendMinutes,
            paymentCooldownSeconds: s.paymentCooldownSeconds,
            adaptivePayLockEnabled: s.adaptivePayLockEnabled,
            adaptivePayWindowSeconds: s.adaptivePayWindowSeconds,
            adaptivePayEscalationCSV: s.adaptivePayEscalationCSV,
            autoDonateEnabled: s.autoDonateEnabled,
            autoDonatePaused: s.autoDonatePaused,
            autoDonateMode: s.autoDonateMode,
            autoDonatePercent: s.autoDonatePercent,
            autoDonateFixedMinutes: s.autoDonateFixedMinutes,
            autoDonateHour: s.autoDonateHour,
            autoSplitSalaryPercent: s.autoSplitSalaryPercent,
            autoSplitQuestPercent: s.autoSplitQuestPercent,
            autoSplitFreezePercent: s.autoSplitFreezePercent,
            salaryEnabled: s.salaryEnabled,
            salaryAmountMinutes: s.salaryAmountMinutes,
            salaryFrequency: s.salaryFrequency,
            coolingRulesJSON: cooling,
            scheduleContractId: nil
        )
    }

    private static func encodeSnapshot(_ snap: ZeitvertragSettingsSnapshot) -> String {
        (try? String(data: JSONEncoder().encode(snap), encoding: .utf8)) ?? ""
    }

    private static func restoreSnapshot(_ json: String, in context: ModelContext) {
        guard let data = json.data(using: .utf8),
              let snap = try? JSONDecoder().decode(ZeitvertragSettingsSnapshot.self, from: data) else { return }
        let s = PaymentService.shared.settings(in: context)
        s.dailyLimitMinutes = snap.dailyLimitMinutes
        if let split = snap.dailyLimitSplitEnabled {
            s.dailyLimitSplitEnabled = split
        }
        if let wd = snap.dailyLimitWeekdayMinutes {
            s.dailyLimitWeekdayMinutes = max(1, wd)
        }
        if let we = snap.dailyLimitWeekendMinutes {
            s.dailyLimitWeekendMinutes = max(1, we)
        }
        s.paymentCooldownSeconds = snap.paymentCooldownSeconds
        s.adaptivePayLockEnabled = snap.adaptivePayLockEnabled
        s.adaptivePayWindowSeconds = snap.adaptivePayWindowSeconds
        s.adaptivePayEscalationCSV = snap.adaptivePayEscalationCSV
        s.autoDonateEnabled = snap.autoDonateEnabled
        s.autoDonatePaused = snap.autoDonatePaused
        s.autoDonateMode = snap.autoDonateMode
        s.autoDonatePercent = snap.autoDonatePercent
        s.autoDonateFixedMinutes = snap.autoDonateFixedMinutes
        s.autoDonateHour = snap.autoDonateHour
        s.autoSplitSalaryPercent = snap.autoSplitSalaryPercent
        s.autoSplitQuestPercent = snap.autoSplitQuestPercent
        s.autoSplitFreezePercent = snap.autoSplitFreezePercent
        s.salaryEnabled = snap.salaryEnabled
        s.salaryAmountMinutes = snap.salaryAmountMinutes
        s.salaryFrequency = snap.salaryFrequency
        restoreCoolingRules(snap.coolingRulesJSON, in: context)
        try? context.save()
    }

    private static func restoreCoolingRules(_ csv: String, in context: ModelContext) {
        let trimmed = csv.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let existing = (try? context.fetch(FetchDescriptor<CoolingRule>())) ?? []
        for rule in existing { context.delete(rule) }
        for (idx, part) in trimmed.split(separator: ",").enumerated() {
            let bits = part.split(separator: ":")
            guard bits.count == 2,
                  let amount = Int(bits[0]),
                  let wait = Int(bits[1]) else { continue }
            context.insert(CoolingRule(amountMinutes: amount, waitSeconds: max(0, wait), sortOrder: idx))
        }
    }
}
