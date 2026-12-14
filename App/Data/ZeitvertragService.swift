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

    static func previewEconomics(days: Int, enabledRules: Int) -> ZeitvertragEconomics {
        let d = max(1, min(90, days))
        let entry = max(10, 5 + d * 2)
        let eligible = d >= minDaysForReward
        let severity = min(1.0, Double(enabledRules) / 8.0)
        let rewardMult = 1.5 + severity * 0.5 // 1.5 … 2.0
        let reward = eligible ? Int((Double(entry) * rewardMult).rounded()) : 0
        let penaltyMult = 1.4 + severity * 0.4 // 1.4 … 1.8
        let penaltyBase = eligible ? reward : max(entry, 20)
        let penalty = max(penaltyBase + 5, Int((Double(max(reward, entry)) * penaltyMult).rounded()))
        return ZeitvertragEconomics(
            days: d,
            entryFee: entry,
            rewardMinutes: reward,
            penaltyMinutes: penalty,
            eligibleForReward: eligible
        )
    }

    static func previewEconomics(for contract: Zeitvertrag, days: Int) -> ZeitvertragEconomics {
        previewEconomics(days: days, enabledRules: contract.enabledRuleCount)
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
            .filter { $0.status == .completed }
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

    static func isSettingLocked(_ key: ZeitvertragLockKey, in context: ModelContext) -> String? {
        guard let c = activeContract(in: context) else { return nil }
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
        return locked ? "vom Vertrag gedeckt" : nil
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
        // Keep applied rules hard until penalty cleared (no restore yet).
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

        // Final daily check for last day
        _ = evaluateDaily(in: context, forceDayKey: nil)
        guard c.status == .active else { return "Vertrag beendet mit Bruch" }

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
        // Same-day grace: don't fail today's incomplete duties until day rolls.
        let current = QuestDay.key(in: context)
        if day == current {
            // Only mark fulfillment if already met; never breach mid-day.
            if dailyDutiesMet(c, dayKey: day, in: context) {
                var keys = c.fulfilledDayKeys
                if !keys.contains(day) {
                    keys.append(day)
                    c.fulfilledDayKeys = keys
                    try? context.save()
                }
            }
            // Optional mini daily freeze
            if c.ruleDailyFreezeMinutes, c.dailyFreezeMinutes > 0 {
                applyDailyFreezeIfNeeded(minutes: c.dailyFreezeMinutes, dayKey: day, in: context)
            }
            return nil
        }

        // Evaluating a past day relative to lastEvaluated
        if c.lastEvaluatedDayKey == day { return nil }

        // If contract started today on this day key, skip breach for start day edge
        let startKey = QuestDay.key(in: context, date: Date(timeIntervalSince1970: c.startedAt))
        if day == startKey, c.lastEvaluatedDayKey.isEmpty {
            c.lastEvaluatedDayKey = day
            if dailyDutiesMet(c, dayKey: day, in: context) {
                var keys = c.fulfilledDayKeys
                keys.append(day)
                c.fulfilledDayKeys = keys
            }
            try? context.save()
            return nil
        }

        let hasDuties = c.ruleMinEarnDaily || c.ruleMinQuestsDaily || c.ruleAutoDonate
        if hasDuties, !c.fulfilledDayKeys.contains(day), !dailyDutiesMet(c, dayKey: day, in: context) {
            let result = breach(c, reason: "Pflichten nicht erfüllt (\(day))", in: context)
            return result.message
        }

        c.lastEvaluatedDayKey = day
        try? context.save()
        return nil
    }

    /// Call on app open: settle expiry, evaluate previous day, process penalty.
    static func processOnLaunch(in context: ModelContext) {
        _ = settleIfExpired(in: context)
        // Evaluate yesterday if needed
        if let c = activeContract(in: context) {
            let today = QuestDay.key(in: context)
            let cal = Calendar.current
            if let y = cal.date(byAdding: .day, value: -1, to: Date()) {
                let yKey = QuestDay.key(in: context, date: y)
                if c.lastEvaluatedDayKey != yKey, yKey != today {
                    // Mark fulfillment for yesterday if met, else breach
                    if dailyDutiesMet(c, dayKey: yKey, in: context) {
                        var keys = c.fulfilledDayKeys
                        if !keys.contains(yKey) {
                            keys.append(yKey)
                            c.fulfilledDayKeys = keys
                        }
                        c.lastEvaluatedDayKey = yKey
                        try? context.save()
                    } else if c.ruleMinEarnDaily || c.ruleMinQuestsDaily || c.ruleAutoDonate {
                        // Only breach if that day was fully inside the contract window
                        let yStart = AppDayClock.logicalDayStart(
                            for: y,
                            resetHour: PaymentService.shared.settings(in: context).questDayResetHour
                        )
                        if yStart.timeIntervalSince1970 >= c.startedAt - 60 {
                            _ = breach(c, reason: "Tag \(yKey) nicht erfüllt", in: context)
                        } else {
                            c.lastEvaluatedDayKey = yKey
                            try? context.save()
                        }
                    } else {
                        c.lastEvaluatedDayKey = yKey
                        try? context.save()
                    }
                }
            }
            _ = evaluateDaily(in: context)
        }
        _ = processPenalty(in: context)
        if let c = activeContract(in: context) {
            TimepayNotifier.rescheduleZeitvertragReminders(for: c)
        }
    }

    static func dailyDutiesMet(_ c: Zeitvertrag, dayKey: String, in context: ModelContext) -> Bool {
        if c.ruleMinQuestsDaily {
            let completions = QuestRewardEngine.shared.completions(dayKey: dayKey, in: context)
            let tasks = completions.filter { $0.kindValue == .task }.count
            if tasks < max(1, c.minQuestsDaily) { return false }
        }
        if c.ruleMinEarnDaily {
            let earned = earnedMinutes(on: dayKey, in: context)
            if earned < max(1, c.minEarnDailyMinutes) { return false }
        }
        if c.ruleAutoDonate {
            let donated = recentDonateOnDay(dayKey, in: context)
            let need: Int
            if c.autoDonateMode == "percent" {
                need = 1 // at least some auto donate recorded
            } else {
                need = max(1, c.autoDonateFixedMinutes)
            }
            if donated < need { return false }
        }
        return true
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
            s.dailyLimitMinutes = max(1, c.dailyLimitMinutes)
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

    private static func upsertContractSchedule(_ c: Zeitvertrag, in context: ModelContext) {
        removeContractSchedule(contractId: c.id, in: context)
        let start = min(23, max(0, c.scheduleStartHour)) * 60
        var end = min(23, max(0, c.scheduleEndHour)) * 60
        if end <= start { end = min(1439, start + 60) }
        let schedule = FreezeSchedule(
            title: "Zeitvertrag \(c.title)",
            weekdayMask: 127,
            startMinutes: start,
            endMinutes: end,
            isEnabled: true
        )
        context.insert(schedule)
        try? context.save()
    }

    private static func removeContractSchedule(contractId: UUID, in context: ModelContext) {
        let all = (try? context.fetch(FetchDescriptor<FreezeSchedule>())) ?? []
        for s in all where s.title.hasPrefix("Zeitvertrag") {
            context.delete(s)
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
        try? context.save()
    }
}
