import Foundation
import SwiftData
import UIKit
import WidgetKit

struct PaymentRequest: Equatable {
    var amountMinutes: Int
    var tagId: String? = nil
    var requestId: String? = nil
    var source: PaymentSource
}

struct PaymentResult: Equatable {
    var success: Bool
    var message: String
    var transactionId: UUID?
    var balanceAfter: Int
    var amountMinutes: Int
}

@MainActor
final class PaymentService {
    static let shared = PaymentService()

    private let debounceDefaultsKey = "timepay.debounce.map"

    func ensureSeedData(in context: ModelContext) {
        if let wallet = fetchWallet(in: context) {
            if wallet.cardNumber.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                wallet.cardNumber = WalletState.makeCardNumber()
            }
            if wallet.ownedCardIds.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                wallet.ownedCardIds = "classic"
            }
            if wallet.selectedCardId.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                wallet.selectedCardId = "classic"
            }
            if !wallet.ownsCard("classic") {
                wallet.addOwnedCard("classic")
            }
        } else {
            context.insert(WalletState(balanceMinutes: 60))
        }
        if let existing = fetchSettings(in: context) {
            // Migrate older installs that defaulted to 15-minute chunks.
            if existing.defaultPayMinutes >= 15 {
                existing.defaultPayMinutes = 1
            }
            // Clear placeholder that never existed as a real Shortcuts name.
            if existing.unlockShortcutName == "TIMEPAY-Unlock" {
                existing.unlockShortcutName = ""
            }
            // Older default (10s) blocked rapid re-pays — tighten.
            if existing.debounceSeconds >= 10 {
                existing.debounceSeconds = 3
            }
        } else {
            context.insert(AppSettings())
        }
        seedDefaultQuestsIfNeeded(in: context)
        reconcileCoolingReservations(in: context)
        try? context.save()
        syncSharedBalance(in: context)
    }

    private func seedDefaultQuestsIfNeeded(in context: ModelContext) {
        let groupCount = (try? context.fetchCount(FetchDescriptor<GoalGroup>())) ?? 0
        guard groupCount == 0 else { return }
        let group = GoalGroup(
            title: "Morgenroutine",
            sortOrder: 0,
            rewardMode: .allRequired,
            groupRewardMinutes: 20,
            requiredCount: 3
        )
        context.insert(group)
        let templates: [(String, String, Int, Bool)] = [
            ("Tagesvers lesen", "book.fill", 2, false),
            ("Beten", "hands.sparkles.fill", 5, false),
            ("Dehnen", "figure.flexibility", 4, false),
            ("Zimmer aufräumen", "house.fill", 5, true),
            ("Lernen", "graduationcap.fill", 10, true)
        ]
        for (i, t) in templates.enumerated() {
            context.insert(DailyGoal(
                groupId: group.id,
                title: t.0,
                iconSF: t.1,
                rewardMinutes: t.2,
                isOptional: t.3,
                sortOrder: i
            ))
        }
    }

    func selectedCardId(in context: ModelContext) -> String {
        fetchWallet(in: context)?.selectedCardId ?? "classic"
    }

    func selectCard(id: String, in context: ModelContext) -> Bool {
        let resolved = id == "winter" ? "classic" : id
        guard let wallet = fetchWallet(in: context), wallet.ownsCard(resolved) || resolved == "classic" else { return false }
        if resolved == "classic", !wallet.ownsCard("classic") {
            wallet.addOwnedCard("classic")
        }
        wallet.selectedCardId = resolved
        wallet.updatedAt = .now
        try? context.save()
        return true
    }

    /// One-time Winter Edition unlock (atmosphere on any selected skin).
    @discardableResult
    func purchaseWinterTheme(in context: ModelContext) -> PaymentResult {
        let price = CardCatalog.winterThemePriceMinutes
        let s = settings(in: context)
        if s.winterThemeOwned || fetchWalletOwnsWinter(in: context) {
            s.winterThemeOwned = true
            s.winterThemeEnabled = true
            try? context.save()
            return PaymentResult(success: true, message: "Winter Theme aktiv", transactionId: nil, balanceAfter: balance(in: context), amountMinutes: 0)
        }
        guard let wallet = fetchWallet(in: context) else {
            return PaymentResult(success: false, message: "Kein Zeitkonto", transactionId: nil, balanceAfter: 0, amountMinutes: price)
        }
        guard wallet.balanceMinutes >= price else {
            return PaymentResult(success: false, message: "Nicht genügend Guthaben", transactionId: nil, balanceAfter: wallet.balanceMinutes, amountMinutes: price)
        }
        let tx = LedgerTransaction(
            kind: .debit,
            amountMinutes: price,
            status: .posted,
            source: .manual,
            note: "Winter Edition"
        )
        context.insert(tx)
        wallet.balanceMinutes -= price
        wallet.updatedAt = .now
        wallet.addOwnedCard("winter")
        if wallet.selectedCardId == "winter" {
            wallet.selectedCardId = "classic"
        }
        s.winterThemeOwned = true
        s.winterThemeEnabled = true
        try? context.save()
        syncSharedBalance(wallet.balanceMinutes, in: context)
        return PaymentResult(success: true, message: "Winter Edition freigeschaltet", transactionId: tx.id, balanceAfter: wallet.balanceMinutes, amountMinutes: price)
    }

    /// Spend minutes on a card skin (does not consume daily screen-time limit).
    @discardableResult
    func purchaseCard(id: String, in context: ModelContext) -> PaymentResult {
        if id == "winter" {
            return purchaseWinterTheme(in: context)
        }
        let skin = CardCatalog.skin(id: id)
        guard let wallet = fetchWallet(in: context) else {
            return PaymentResult(success: false, message: "Kein Zeitkonto", transactionId: nil, balanceAfter: 0, amountMinutes: skin.priceMinutes)
        }
        if wallet.ownsCard(id) {
            wallet.selectedCardId = id
            try? context.save()
            return PaymentResult(success: true, message: "Karte aktiv", transactionId: nil, balanceAfter: wallet.balanceMinutes, amountMinutes: 0)
        }
        let price = skin.priceMinutes
        if price > 0 {
            guard wallet.balanceMinutes >= price else {
                return PaymentResult(
                    success: false,
                    message: "Nicht genügend Guthaben",
                    transactionId: nil,
                    balanceAfter: wallet.balanceMinutes,
                    amountMinutes: price
                )
            }
            let tx = LedgerTransaction(
                kind: .debit,
                amountMinutes: price,
                status: .posted,
                source: .manual,
                note: "Karte: \(skin.name)"
            )
            context.insert(tx)
            wallet.balanceMinutes -= price
            wallet.updatedAt = .now
            wallet.addOwnedCard(id)
            wallet.selectedCardId = id
            try? context.save()
            syncSharedBalance(wallet.balanceMinutes, in: context)
            return PaymentResult(
                success: true,
                message: "\(skin.name) freigeschaltet",
                transactionId: tx.id,
                balanceAfter: wallet.balanceMinutes,
                amountMinutes: price
            )
        } else {
            wallet.addOwnedCard(id)
            wallet.selectedCardId = id
            try? context.save()
            return PaymentResult(success: true, message: "\(skin.name) aktiv", transactionId: nil, balanceAfter: wallet.balanceMinutes, amountMinutes: 0)
        }
    }

    func balance(in context: ModelContext) -> Int {
        fetchWallet(in: context)?.balanceMinutes ?? 0
    }

    func savingsBalance(in context: ModelContext) -> Int {
        fetchWallet(in: context)?.savingsBalanceMinutes ?? 0
    }

    func isSavingsOpen(in context: ModelContext) -> Bool {
        fetchWallet(in: context)?.savingsOpened == true
    }

    @discardableResult
    func openSavingsAccount(in context: ModelContext) -> Bool {
        guard let wallet = fetchWallet(in: context) else { return false }
        guard !wallet.savingsOpened else { return true }
        wallet.savingsOpened = true
        wallet.updatedAt = .now
        try? context.save()
        return true
    }

    @discardableResult
    func setSavingsGoal(_ minutes: Int, in context: ModelContext) -> Bool {
        guard let wallet = fetchWallet(in: context), wallet.savingsOpened else { return false }
        wallet.savingsGoalMinutes = max(0, minutes)
        try? context.save()
        return true
    }

    /// Move minutes from spendable wallet → savings (atomic).
    @discardableResult
    func depositToSavings(
        amountMinutes: Int,
        requestId: String,
        note: String? = nil,
        in context: ModelContext
    ) -> PaymentResult {
        let amount = amountMinutes
        guard amount > 0, let wallet = fetchWallet(in: context), wallet.savingsOpened else {
            return PaymentResult(success: false, message: "Einzahlung fehlgeschlagen", transactionId: nil, balanceAfter: balance(in: context), amountMinutes: amount)
        }
        if recentHasRequestId(requestId, in: context) {
            return PaymentResult(success: false, message: "Bereits verbucht", transactionId: nil, balanceAfter: wallet.balanceMinutes, amountMinutes: amount)
        }
        guard wallet.balanceMinutes >= amount else {
            return PaymentResult(success: false, message: "Nicht genügend Guthaben", transactionId: nil, balanceAfter: wallet.balanceMinutes, amountMinutes: amount)
        }
        let tx = LedgerTransaction(
            kind: .debit,
            amountMinutes: amount,
            status: .posted,
            requestId: requestId,
            source: .manual,
            note: note ?? "Sparkonto Einzahlung \(amount) Min"
        )
        context.insert(tx)
        wallet.balanceMinutes -= amount
        wallet.savingsBalanceMinutes += amount
        wallet.updatedAt = .now
        try? context.save()
        syncSharedBalance(wallet.balanceMinutes, in: context)
        return PaymentResult(success: true, message: "Eingezahlt", transactionId: tx.id, balanceAfter: wallet.balanceMinutes, amountMinutes: amount)
    }

    /// Move minutes from savings → spendable wallet (atomic). Does not start unlock sessions.
    @discardableResult
    func withdrawFromSavings(amountMinutes: Int, requestId: String, in context: ModelContext) -> PaymentResult {
        let amount = amountMinutes
        if isAccountFrozen(in: context) {
            return PaymentResult(success: false, message: "Konto eingefroren — keine Auszahlung", transactionId: nil, balanceAfter: balance(in: context), amountMinutes: amount)
        }
        guard amount > 0, let wallet = fetchWallet(in: context), wallet.savingsOpened else {
            return PaymentResult(success: false, message: "Auszahlung fehlgeschlagen", transactionId: nil, balanceAfter: balance(in: context), amountMinutes: amount)
        }
        if recentHasRequestId(requestId, in: context) {
            return PaymentResult(success: false, message: "Bereits verbucht", transactionId: nil, balanceAfter: wallet.balanceMinutes, amountMinutes: amount)
        }
        guard wallet.savingsBalanceMinutes >= amount else {
            return PaymentResult(success: false, message: "Sparkonto zu niedrig", transactionId: nil, balanceAfter: wallet.balanceMinutes, amountMinutes: amount)
        }
        let tx = LedgerTransaction(
            kind: .credit,
            amountMinutes: amount,
            status: .posted,
            requestId: requestId,
            source: .manual,
            note: "Sparkonto Auszahlung \(amount) Min"
        )
        context.insert(tx)
        wallet.savingsBalanceMinutes -= amount
        wallet.balanceMinutes += amount
        wallet.updatedAt = .now
        try? context.save()
        syncSharedBalance(wallet.balanceMinutes, in: context)
        return PaymentResult(success: true, message: "Ausgezahlt", transactionId: tx.id, balanceAfter: wallet.balanceMinutes, amountMinutes: amount)
    }

    /// Remove minutes from spendable wallet (quest undo / corrections). Not a screen-time unlock.
    @discardableResult
    func clawback(amountMinutes: Int, note: String, in context: ModelContext) -> PaymentResult {
        let amount = amountMinutes
        guard amount > 0, let wallet = fetchWallet(in: context) else {
            return PaymentResult(success: false, message: "Rückbuchung fehlgeschlagen", transactionId: nil, balanceAfter: balance(in: context), amountMinutes: amount)
        }
        let take = min(amount, wallet.balanceMinutes)
        guard take > 0 else {
            return PaymentResult(success: true, message: "Kein Guthaben zum Rückbuchen", transactionId: nil, balanceAfter: wallet.balanceMinutes, amountMinutes: 0)
        }
        let tx = LedgerTransaction(
            kind: .debit,
            amountMinutes: take,
            status: .posted,
            source: .manual,
            note: note
        )
        context.insert(tx)
        wallet.balanceMinutes -= take
        wallet.updatedAt = .now
        try? context.save()
        syncSharedBalance(wallet.balanceMinutes, in: context)
        return PaymentResult(success: true, message: "−\(take) Min", transactionId: tx.id, balanceAfter: wallet.balanceMinutes, amountMinutes: take)
    }

    /// Permanent symbolic donation — minutes leave the wallet forever.
    @discardableResult
    func donateMinutes(
        amountMinutes: Int,
        requestId: String,
        note: String? = nil,
        in context: ModelContext
    ) -> PaymentResult {
        let amount = amountMinutes
        guard amount > 0, let wallet = fetchWallet(in: context) else {
            return PaymentResult(success: false, message: "Spende fehlgeschlagen", transactionId: nil, balanceAfter: balance(in: context), amountMinutes: amount)
        }
        if recentHasRequestId(requestId, in: context) {
            return PaymentResult(success: false, message: "Bereits verbucht", transactionId: nil, balanceAfter: wallet.balanceMinutes, amountMinutes: amount)
        }
        let take = min(amount, max(0, wallet.balanceMinutes))
        guard take > 0 else {
            return PaymentResult(success: false, message: "Nicht genügend Guthaben", transactionId: nil, balanceAfter: wallet.balanceMinutes, amountMinutes: amount)
        }
        let tx = LedgerTransaction(
            kind: .debit,
            amountMinutes: take,
            status: .posted,
            requestId: requestId,
            source: .manual,
            note: note ?? "Zeitspende \(take) Min"
        )
        context.insert(tx)
        wallet.balanceMinutes -= take
        wallet.updatedAt = .now
        try? context.save()
        syncSharedBalance(wallet.balanceMinutes, in: context)
        return PaymentResult(success: true, message: "Gespendet", transactionId: tx.id, balanceAfter: wallet.balanceMinutes, amountMinutes: take)
    }

    func donatedThisMonth(in context: ModelContext) -> Int {
        let cal = Calendar.current
        let start = cal.date(from: cal.dateComponents([.year, .month], from: Date())) ?? Date()
        return recentTransactions(in: context, limit: 200)
            .filter { ($0.note ?? "").hasPrefix("Zeitspende") && $0.createdAt >= start && $0.kindValue == .debit }
            .reduce(0) { $0 + $1.amountMinutes }
    }

    func donatedLifetime(in context: ModelContext) -> Int {
        let settings = settings(in: context)
        let fromLedger = recentTransactions(in: context, limit: 400)
            .filter { ($0.note ?? "").hasPrefix("Zeitspende") && $0.kindValue == .debit }
            .reduce(0) { $0 + $1.amountMinutes }
        return max(settings.autoDonateLifetimeMinutes, fromLedger)
    }

    /// Change daily limit when unlocked; starts change lock.
    @discardableResult
    func updateDailyLimit(_ newLimit: Int, in context: ModelContext) -> (ok: Bool, message: String) {
        let guardCheck = PaymentAuthorization.assertSettingsEditable(in: context)
        if !guardCheck.ok { return (false, guardCheck.message) }
        let contractCheck = ZeitvertragService.assertAllowsEdit(.dailyLimit, in: context)
        if !contractCheck.ok { return (false, contractCheck.message) }
        let s = settings(in: context)
        _ = s.applyPendingLimitLockIfDue()
        if s.isDailyLimitLocked {
            if let until = s.dailyLimitUnlockDate {
                return (false, "Gesperrt bis \(until.formatted(date: .omitted, time: .shortened))")
            }
            return (false, "Änderungsschutz aktiv")
        }
        let clamped = min(600, max(10, newLimit))
        let old = s.dailyLimitMinutes
        guard clamped != old else { return (true, "Unverändert") }
        s.dailyLimitMinutes = clamped
        // Keep split caps in sync when the user edits the single/base limit.
        if !s.dailyLimitSplitEnabled {
            s.dailyLimitWeekdayMinutes = clamped
            s.dailyLimitWeekendMinutes = max(clamped, s.dailyLimitWeekendMinutes)
        }
        if s.limitChangeLockSeconds > 0 {
            s.limitNextChangeAt = Date().timeIntervalSince1970 + Double(s.limitChangeLockSeconds)
        }
        context.insert(LimitChangeLog(summary: "Tageslimit \(old) → \(clamped) Min"))
        try? context.save()
        return (true, "Tageslimit \(clamped) Min")
    }

    /// Update weekday/weekend split caps (Face ID already done by caller UI).
    @discardableResult
    func updateDailyLimitSplit(
        enabled: Bool,
        weekdayMinutes: Int,
        weekendMinutes: Int,
        in context: ModelContext
    ) -> (ok: Bool, message: String) {
        let guardCheck = PaymentAuthorization.assertSettingsEditable(in: context)
        if !guardCheck.ok { return (false, guardCheck.message) }
        let contractCheck = ZeitvertragService.assertAllowsEdit(.dailyLimit, in: context)
        if !contractCheck.ok { return (false, contractCheck.message) }
        let s = settings(in: context)
        _ = s.applyPendingLimitLockIfDue()
        if s.isDailyLimitLocked {
            if let until = s.dailyLimitUnlockDate {
                return (false, "Gesperrt bis \(until.formatted(date: .omitted, time: .shortened))")
            }
            return (false, "Änderungsschutz aktiv")
        }
        let wd = min(600, max(10, weekdayMinutes))
        let we = min(600, max(10, weekendMinutes))
        s.dailyLimitSplitEnabled = enabled
        s.dailyLimitWeekdayMinutes = wd
        s.dailyLimitWeekendMinutes = we
        if enabled {
            // Base field tracks today's effective cap for older UI/backups.
            s.dailyLimitMinutes = s.effectiveDailyLimit()
        } else {
            s.dailyLimitMinutes = wd
        }
        if s.limitChangeLockSeconds > 0 {
            s.limitNextChangeAt = Date().timeIntervalSince1970 + Double(s.limitChangeLockSeconds)
        }
        let summary = enabled
            ? "Tageslimit Mo–Fr \(wd) / Sa–So \(we) Min"
            : "Tageslimit \(wd) Min (ein Wert)"
        context.insert(LimitChangeLog(summary: summary))
        try? context.save()
        return (true, summary)
    }

    /// Update lock duration. Activating locks the current limit immediately.
    @discardableResult
    func updateLimitLockSeconds(_ seconds: Int, in context: ModelContext) -> (ok: Bool, message: String) {
        let guardCheck = PaymentAuthorization.assertSettingsEditable(in: context)
        if !guardCheck.ok { return (false, guardCheck.message) }
        let s = settings(in: context)
        s.applyPendingLimitLockIfDue()
        let next = max(0, seconds)
        let current = s.limitChangeLockSeconds
        if next >= current || !s.isDailyLimitLocked {
            s.limitChangeLockSeconds = next
            s.pendingLimitLockSeconds = -1
            // Lock current setting right away — no extra change allowed after activation.
            if next > 0 {
                s.limitNextChangeAt = Date().timeIntervalSince1970 + Double(next)
            } else {
                s.limitNextChangeAt = 0
            }
            context.insert(LimitChangeLog(summary: "Änderungsschutz → \(Self.lockLabel(next))"))
            try? context.save()
            return (true, next > 0 ? "Tageslimit jetzt gesperrt (\(Self.lockLabel(next)))" : "Änderungsschutz aus")
        }
        // Shortening while locked — defer.
        s.pendingLimitLockSeconds = next
        context.insert(LimitChangeLog(summary: "Änderungsschutz ab \(s.dailyLimitUnlockDate?.formatted() ?? "Ende"): \(Self.lockLabel(next))"))
        try? context.save()
        return (true, "Verkürzung gilt erst nach Ablauf der Sperre")
    }

    nonisolated static func lockLabel(_ seconds: Int) -> String {
        if seconds == 0 { return "Keine Sperre" }
        if seconds % 86400 == 0 { return "\(seconds / 86400) Tage" }
        if seconds % 3600 == 0 { return "\(seconds / 3600) Stunden" }
        if seconds % 60 == 0 { return "\(seconds / 60) Minuten" }
        return "\(seconds)s"
    }

    // MARK: - Salary change lock

    @discardableResult
    func updateSalary(
        enabled: Bool,
        amountMinutes: Int,
        frequency: String,
        payHour: Int = 8,
        weekday: Int = 6,
        monthDay: Int = 1,
        in context: ModelContext
    ) -> (ok: Bool, message: String) {
        let guardCheck = PaymentAuthorization.assertSettingsEditable(in: context)
        if !guardCheck.ok { return (false, guardCheck.message) }
        let contractCheck = ZeitvertragService.assertAllowsEdit(.salary, in: context)
        if !contractCheck.ok { return (false, contractCheck.message) }
        let s = settings(in: context)
        _ = s.applyPendingSalaryLockIfDue()
        if s.isSalaryLocked {
            if let until = s.salaryUnlockDate {
                return (false, "Gehalt gesperrt bis \(until.formatted(date: .omitted, time: .shortened))")
            }
            return (false, "Änderungsschutz aktiv")
        }
        let clamped = min(1000, max(5, amountMinutes))
        let hour = min(23, max(0, payHour))
        let day = min(7, max(1, weekday))
        let md = min(31, max(1, monthDay))
        let oldAmount = s.salaryAmountMinutes
        let oldEnabled = s.salaryEnabled
        let oldFreq = s.salaryFrequency
        let oldHour = s.salaryPayHour
        let oldWeekday = s.salaryWeekday
        let oldMonthDay = s.salaryMonthDay
        s.salaryEnabled = enabled
        s.salaryAmountMinutes = clamped
        s.salaryFrequency = frequency
        s.salaryPayHour = hour
        s.salaryWeekday = day
        s.salaryMonthDay = md
        let changed = enabled != oldEnabled || clamped != oldAmount || frequency != oldFreq
            || hour != oldHour || day != oldWeekday || md != oldMonthDay
        if s.salaryChangeLockSeconds > 0, changed {
            s.salaryNextChangeAt = Date().timeIntervalSince1970 + Double(s.salaryChangeLockSeconds)
        }
        let freq = SalaryFrequency(rawValue: frequency) ?? .weekly
        let summary = enabled
            ? "Gehalt \(clamped) Min · \(SalaryService.scheduleSummary(frequency: freq, settings: s))"
            : "Gehalt aus"
        context.insert(LimitChangeLog(summary: summary))
        try? context.save()
        return (true, summary)
    }

    @discardableResult
    func updateQuestDayResetHour(_ hour: Int, in context: ModelContext) -> (ok: Bool, message: String) {
        let guardCheck = PaymentAuthorization.assertSettingsEditable(in: context)
        if !guardCheck.ok { return (false, guardCheck.message) }
        let s = settings(in: context)
        let next = min(23, max(0, hour))
        s.questDayResetHour = next
        context.insert(LimitChangeLog(summary: "Quest-Tageswechsel → \(AppDayClock.hourLabel(next))"))
        try? context.save()
        return (true, "Quests wechseln um \(AppDayClock.hourLabel(next))")
    }

    @discardableResult
    func updateSalaryLockSeconds(_ seconds: Int, in context: ModelContext) -> (ok: Bool, message: String) {
        let guardCheck = PaymentAuthorization.assertSettingsEditable(in: context)
        if !guardCheck.ok { return (false, guardCheck.message) }
        let s = settings(in: context)
        s.applyPendingSalaryLockIfDue()
        let next = max(0, seconds)
        let current = s.salaryChangeLockSeconds
        if next >= current || !s.isSalaryLocked {
            s.salaryChangeLockSeconds = next
            s.pendingSalaryLockSeconds = -1
            if next > 0 {
                s.salaryNextChangeAt = Date().timeIntervalSince1970 + Double(next)
            } else {
                s.salaryNextChangeAt = 0
            }
            context.insert(LimitChangeLog(summary: "Gehalt-Änderungsschutz → \(Self.lockLabel(next))"))
            try? context.save()
            return (true, next > 0 ? "Gehalt jetzt gesperrt (\(Self.lockLabel(next)))" : "Gehalt-Schutz aus")
        }
        s.pendingSalaryLockSeconds = next
        try? context.save()
        return (true, "Verkürzung gilt erst nach Ablauf der Sperre")
    }

    // MARK: - Account freeze

    func isAccountFrozen(in context: ModelContext) -> Bool {
        let s = settings(in: context)
        _ = settleExpiredAccountFreeze(in: context)
        return s.isAccountFrozen
    }

    /// Starts an irreversible freeze until `until`. Live Activity only if duration ≤ 4h.
    @discardableResult
    func startAccountFreeze(reason: String, durationSeconds: Int, in context: ModelContext) -> (ok: Bool, message: String) {
        let guardCheck = PaymentAuthorization.assertSettingsEditable(in: context)
        if !guardCheck.ok { return (false, guardCheck.message) }
        let s = settings(in: context)
        _ = settleExpiredAccountFreeze(in: context)
        guard !s.isAccountFrozen else { return (false, "Konto ist bereits eingefroren") }
        let seconds = max(60, durationSeconds)
        let trimmed = reason.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return (false, "Grund fehlt") }
        let now = Date().timeIntervalSince1970
        let freezeId = UUID().uuidString
        s.accountFreezeActive = true
        s.accountFreezeUntil = now + Double(seconds)
        s.accountFreezeReason = String(trimmed.prefix(80))
        s.accountFreezeStartedAt = now
        s.accountFreezeId = freezeId
        let previewBonus = FreezeBonus.minutes(
            startedAtUnix: now,
            untilUnix: now + Double(seconds),
            alreadyCreditedByDay: FreezeBonus.parseDayLedger(s.freezeBonusDayLedgerCSV)
        ).total
        let bonusNote = previewBonus > 0 ? " · Bonus bis \(previewBonus) Min" : " · kein Bonus (zu kurz / Tageslimit)"
        context.insert(LimitChangeLog(summary: "Konto eingefroren: \(s.accountFreezeReason) · \(Self.lockLabel(seconds))\(bonusNote)"))
        try? context.save()

        // App-internal freeze only — never fire Lock/Unlock shortcuts.
        // Screen Time stays as-is; TIMEPAY simply blocks pay/unlock until freeze ends.

        if seconds <= 4 * 3600 {
            FreezeLiveActivityController.shared.start(
                reason: s.accountFreezeReason,
                endDate: Date(timeIntervalSince1970: s.accountFreezeUntil),
                bonusMinutes: previewBonus
            )
        }
        return (
            true,
            previewBonus > 0
                ? "Konto eingefroren · danach bis \(previewBonus) Min Bonus"
                : "Konto eingefroren · noch kein Bonus bei dieser Dauer"
        )
    }

    /// Clears expired freeze and credits Freeze Bonus once (idempotent).
    @discardableResult
    func settleExpiredAccountFreeze(in context: ModelContext) -> FreezeSettlement {
        let s = settings(in: context)
        guard let snap = s.settleExpiredFreezeSnapshot() else { return .none }
        try? context.save()
        Task { await FreezeLiveActivityController.shared.stop(immediate: true) }

        let allocation = FreezeBonus.minutes(
            startedAtUnix: snap.startedAt,
            untilUnix: snap.until,
            alreadyCreditedByDay: FreezeBonus.parseDayLedger(s.freezeBonusDayLedgerCSV)
        )
        let bonus = allocation.total
        guard bonus > 0 else {
            return FreezeSettlement(cleared: true, bonusMinutes: 0, credited: false, message: "Freeze beendet")
        }

        if s.lastFreezeBonusId == snap.freezeId {
            return FreezeSettlement(cleared: true, bonusMinutes: bonus, credited: false, message: "Bonus bereits gutgeschrieben")
        }
        let req = FreezeBonus.requestId(freezeId: snap.freezeId)
        if recentHasRequestId(req, in: context) {
            s.lastFreezeBonusId = snap.freezeId
            try? context.save()
            return FreezeSettlement(cleared: true, bonusMinutes: bonus, credited: false, message: "Bonus bereits gutgeschrieben")
        }

        let result = credit(
            amountMinutes: bonus,
            note: "Freeze Bonus (+\(bonus) Min · 10 %, max \(FreezeBonus.maxMinutesPerDay)/Tag)",
            requestId: req,
            autoSplit: .freezeBonus,
            in: context
        )
        if result.success {
            s.lastFreezeBonusId = snap.freezeId
            s.freezeBonusDayLedgerCSV = FreezeBonus.mergeDayLedger(s.freezeBonusDayLedgerCSV, adding: allocation.byDay)
            context.insert(LimitChangeLog(summary: "Freeze Bonus +\(bonus) Min"))
            try? context.save()
            let newlyCredited = result.amountMinutes > 0
            if newlyCredited {
                NotificationCenter.default.post(
                    name: .timepayFreezeBonusCredited,
                    object: nil,
                    userInfo: ["minutes": bonus]
                )
            }
            return FreezeSettlement(
                cleared: true,
                bonusMinutes: bonus,
                credited: newlyCredited,
                message: result.message
            )
        }
        return FreezeSettlement(cleared: true, bonusMinutes: bonus, credited: false, message: result.message)
    }

    func clearExpiredAccountFreeze(in context: ModelContext) {
        _ = settleExpiredAccountFreeze(in: context)
    }

    private func recentHasRequestId(_ requestId: String, in context: ModelContext) -> Bool {
        guard !requestId.isEmpty else { return false }
        // Primary freeze-bonus guard is `lastFreezeBonusId`; ledger scan backs other idempotent credits.
        return recentTransactions(in: context, limit: 120).contains { $0.requestId == requestId }
    }

    func settings(in context: ModelContext) -> AppSettings {
        if let existing = fetchSettings(in: context) { return existing }
        let created = AppSettings()
        context.insert(created)
        try? context.save()
        return created
    }

    /// Balance minus cooling reservations.
    func spendableBalance(in context: ModelContext) -> Int {
        let s = settings(in: context)
        return max(0, balance(in: context) - max(0, s.reservedMinutes))
    }

    @discardableResult
    func attemptPayment(_ request: PaymentRequest, in context: ModelContext, bypassCoolingGate: Bool = false) -> PaymentResult {
        let amount = request.amountMinutes
        guard amount > 0 else {
            return PaymentResult(success: false, message: "Ungültiger Betrag", transactionId: nil, balanceAfter: balance(in: context), amountMinutes: amount)
        }

        let gate = PaymentAuthorization.evaluatePayout(
            amountMinutes: amount,
            in: context,
            ignoreCooling: bypassCoolingGate
        )
        if case .coolingRequired = gate.block {
            return PaymentResult(
                success: false,
                message: "Cooling Period erforderlich",
                transactionId: nil,
                balanceAfter: balance(in: context),
                amountMinutes: amount
            )
        }
        if !gate.allowed, gate.block != nil {
            return PaymentResult(
                success: false,
                message: gate.message,
                transactionId: nil,
                balanceAfter: balance(in: context),
                amountMinutes: amount
            )
        }

        let settings = settings(in: context)
        refreshDailyLimitIfNeeded(settings)
        if isDuplicate(request, debounceSeconds: settings.debounceSeconds) {
            return PaymentResult(
                success: false,
                message: "Doppelter Scan ignoriert",
                transactionId: nil,
                balanceAfter: balance(in: context),
                amountMinutes: amount
            )
        }

        guard let wallet = fetchWallet(in: context) else {
            return PaymentResult(success: false, message: "Kein Zeitkonto", transactionId: nil, balanceAfter: 0, amountMinutes: amount)
        }

        let tx = LedgerTransaction(
            kind: .debit,
            amountMinutes: amount,
            status: .pending,
            tagId: request.tagId,
            requestId: request.requestId ?? UUID().uuidString,
            source: request.source,
            note: "Zahlung \(amount) Min"
        )
        context.insert(tx)

        let available = wallet.balanceMinutes - max(0, settings.reservedMinutes)
        // When completing a cooled payment, reservation already holds the amount.
        let need = bypassCoolingGate ? amount : amount
        let pool = bypassCoolingGate ? wallet.balanceMinutes : available
        if pool < need {
            tx.status = TransactionStatus.failed.rawValue
            try? context.save()
            rememberDebounce(request)
            return PaymentResult(
                success: false,
                message: "Nicht genügend Guthaben",
                transactionId: tx.id,
                balanceAfter: wallet.balanceMinutes,
                amountMinutes: amount
            )
        }

        let limitToday = settings.effectiveDailyLimit()
        let remainingToday = max(0, limitToday - settings.dailySpentMinutes)
        if amount > remainingToday {
            tx.status = TransactionStatus.failed.rawValue
            try? context.save()
            rememberDebounce(request)
            return PaymentResult(
                success: false,
                message: "Tageslimit erreicht (\(settings.dailySpentMinutes)/\(limitToday) Min)",
                transactionId: tx.id,
                balanceAfter: wallet.balanceMinutes,
                amountMinutes: amount
            )
        }

        if bypassCoolingGate {
            settings.reservedMinutes = max(0, settings.reservedMinutes - amount)
        }
        wallet.balanceMinutes -= amount
        wallet.updatedAt = .now
        settings.dailySpentMinutes += amount
        tx.status = TransactionStatus.posted.rawValue
        let now = Date()
        if settings.paymentCooldownSeconds > 0 {
            settings.paymentCooldownUntil = now.timeIntervalSince1970 + Double(settings.paymentCooldownSeconds)
        }
        AdaptivePayLock.recordSuccessfulPay(settings: settings, now: now)
        try? context.save()
        rememberDebounce(request)
        syncSharedBalance(wallet.balanceMinutes, in: context)

        return PaymentResult(
            success: true,
            message: "Zahlung erfolgreich",
            transactionId: tx.id,
            balanceAfter: wallet.balanceMinutes,
            amountMinutes: amount
        )
    }

    // MARK: - Cooling reservation

    @discardableResult
    func startCoolingReservation(amountMinutes: Int, waitSeconds: Int, source: PaymentSource, in context: ModelContext) -> (ok: Bool, message: String, pending: PendingCoolingPayment?) {
        let amount = amountMinutes
        let gate = PaymentAuthorization.evaluatePayout(amountMinutes: amount, in: context, ignoreCooling: true)
        guard gate.allowed else {
            return (false, gate.message, nil)
        }
        if PaymentAuthorization.hasActiveReservation(in: context) {
            return (false, "Cooling Period läuft bereits", nil)
        }
        let s = settings(in: context)
        guard spendableBalance(in: context) >= amount else {
            return (false, "Nicht genügend Guthaben", nil)
        }
        let pending = PendingCoolingPayment(
            amountMinutes: amount,
            waitSeconds: max(0, waitSeconds),
            source: source
        )
        context.insert(pending)
        s.reservedMinutes += amount
        try? context.save()
        TimepayNotifier.scheduleCoolingReady(at: Date(timeIntervalSince1970: pending.readyAt), amount: amount)
        return (true, "Cooling Period gestartet", pending)
    }

    @discardableResult
    func cancelCoolingReservation(_ pending: PendingCoolingPayment, in context: ModelContext) -> (ok: Bool, message: String) {
        guard pending.isActive else { return (false, "Keine aktive Reservierung") }
        let s = settings(in: context)
        s.reservedMinutes = max(0, s.reservedMinutes - pending.amountMinutes)
        pending.status = "cancelled"
        // Reserved minutes never left the wallet balance — only blocked spendable.
        let audit = LedgerTransaction(
            kind: .debit,
            amountMinutes: 0,
            status: .failed,
            requestId: pending.requestId + "-cancel",
            source: .manual,
            note: "Cooling abgebrochen (\(pending.amountMinutes) Min freigegeben)"
        )
        context.insert(audit)
        try? context.save()
        TimepayNotifier.cancelCoolingReady()
        return (true, "Zahlung abgebrochen — Betrag freigegeben")
    }

    @discardableResult
    func completeCoolingReservation(_ pending: PendingCoolingPayment, in context: ModelContext) -> PaymentResult {
        guard pending.isActive else {
            return PaymentResult(success: false, message: "Keine aktive Reservierung", transactionId: nil, balanceAfter: balance(in: context), amountMinutes: pending.amountMinutes)
        }
        guard pending.isReady else {
            return PaymentResult(success: false, message: "Cooling Period läuft noch", transactionId: nil, balanceAfter: balance(in: context), amountMinutes: pending.amountMinutes)
        }
        let request = PaymentRequest(
            amountMinutes: pending.amountMinutes,
            tagId: nil,
            requestId: pending.requestId,
            source: PaymentSource(rawValue: pending.source) ?? .manual
        )
        let result = attemptPayment(request, in: context, bypassCoolingGate: true)
        if result.success {
            pending.status = "completed"
            try? context.save()
            TimepayNotifier.cancelCoolingReady()
        }
        return result
    }

    /// Clears orphaned cooling state (crash / rules removed / reservedMinutes drift).
    func reconcileCoolingReservations(in context: ModelContext) {
        let pending = (try? context.fetch(FetchDescriptor<PendingCoolingPayment>())) ?? []
        let active = pending.filter(\.isActive)
        let rules = (try? context.fetch(FetchDescriptor<CoolingRule>())) ?? []
        let s = settings(in: context)

        if rules.isEmpty {
            for p in active { p.status = "cancelled" }
            if s.reservedMinutes != 0 || !active.isEmpty {
                s.reservedMinutes = 0
                TimepayNotifier.cancelCoolingReady()
                try? context.save()
            }
            return
        }

        // Drop reservations that no longer match any rule amount (legacy / corrupted).
        var changed = false
        for p in active {
            let wait = PaymentAuthorization.coolingWait(for: p.amountMinutes, in: context)
            if wait <= 0 {
                p.status = "cancelled"
                changed = true
            }
        }
        let still = pending.filter(\.isActive)
        let sum = still.reduce(0) { $0 + $1.amountMinutes }
        if s.reservedMinutes != sum {
            s.reservedMinutes = sum
            changed = true
        }
        if still.isEmpty {
            TimepayNotifier.cancelCoolingReady()
        }
        if changed { try? context.save() }
    }

    @discardableResult
    func cancelAllCoolingReservations(in context: ModelContext) -> Int {
        let pending = (try? context.fetch(FetchDescriptor<PendingCoolingPayment>())) ?? []
        let active = pending.filter(\.isActive)
        guard !active.isEmpty else {
            let s = settings(in: context)
            if s.reservedMinutes != 0 {
                s.reservedMinutes = 0
                try? context.save()
            }
            return 0
        }
        for p in active {
            _ = cancelCoolingReservation(p, in: context)
        }
        return active.count
    }

    @discardableResult
    func credit(
        amountMinutes: Int,
        note: String,
        requestId: String? = nil,
        autoSplit: AutoSplitIncome? = nil,
        in context: ModelContext
    ) -> PaymentResult {
        guard amountMinutes > 0, let wallet = fetchWallet(in: context) else {
            return PaymentResult(success: false, message: "Aufstocken fehlgeschlagen", transactionId: nil, balanceAfter: balance(in: context), amountMinutes: amountMinutes)
        }
        if let requestId, !requestId.isEmpty, recentHasRequestId(requestId, in: context) {
            return PaymentResult(
                success: true,
                message: "Bereits gutgeschrieben",
                transactionId: nil,
                balanceAfter: wallet.balanceMinutes,
                amountMinutes: 0
            )
        }
        let tx = LedgerTransaction(
            kind: .credit,
            amountMinutes: amountMinutes,
            status: .posted,
            requestId: requestId,
            source: .manual,
            note: note
        )
        context.insert(tx)
        wallet.balanceMinutes += amountMinutes
        wallet.updatedAt = .now
        try? context.save()
        syncSharedBalance(wallet.balanceMinutes, in: context)

        // Split to savings before debt collection so savings get their share of new earnings.
        if let autoSplit {
            _ = TimepayAutomation.applyAutoSplit(source: autoSplit, earnedMinutes: amountMinutes, in: context)
        }

        // Remaining main-wallet minutes can service open time-credit debt (skip the credit-loan itself).
        if !(note.hasPrefix("Kredit +")) {
            let left = balance(in: context)
            _ = collectCreditRepayment(upTo: left, in: context)
        }

        return PaymentResult(
            success: true,
            message: "+\(amountMinutes) Min",
            transactionId: tx.id,
            balanceAfter: balance(in: context),
            amountMinutes: amountMinutes
        )
    }

    /// Debit wallet toward open credit debt. Returns minutes collected.
    @discardableResult
    func collectCreditRepayment(upTo amountMinutes: Int, in context: ModelContext) -> Int {
        let settings = settings(in: context)
        let owed = settings.creditRepayMinutes
        guard owed > 0, amountMinutes > 0, let wallet = fetchWallet(in: context) else { return 0 }
        let take = min(owed, amountMinutes, wallet.balanceMinutes)
        guard take > 0 else { return 0 }

        wallet.balanceMinutes -= take
        wallet.updatedAt = .now
        settings.creditRepayMinutes = owed - take
        if settings.creditRepayMinutes <= 0 {
            CreditService.clearCreditMetadata(settings)
            TimepayNotifier.cancelCreditReminders()
        }
        context.insert(LedgerTransaction(
            kind: .debit,
            amountMinutes: take,
            status: .posted,
            source: .manual,
            note: "Kreditrückzahlung (\(take) Min)"
        ))
        try? context.save()
        syncSharedBalance(wallet.balanceMinutes, in: context)
        return take
    }

    /// Daily enforcement: debit wallet toward credit debt while leaving `walletFloor` minutes on the account.
    @discardableResult
    func enforceCreditCollection(walletFloor: Int, in context: ModelContext) -> Int {
        let settings = settings(in: context)
        let owed = settings.creditRepayMinutes
        guard owed > 0, let wallet = fetchWallet(in: context) else { return 0 }
        let floor = max(0, walletFloor)
        let available = max(0, wallet.balanceMinutes - floor)
        let take = min(owed, available)
        guard take > 0 else { return 0 }

        wallet.balanceMinutes -= take
        wallet.updatedAt = .now
        settings.creditRepayMinutes = owed - take
        if settings.creditRepayMinutes <= 0 {
            CreditService.clearCreditMetadata(settings)
            TimepayNotifier.cancelCreditReminders()
        }
        context.insert(LedgerTransaction(
            kind: .debit,
            amountMinutes: take,
            status: .posted,
            source: .manual,
            note: "Kredit Zwangsvollstreckung (\(take) Min, Reserve \(floor))"
        ))
        try? context.save()
        syncSharedBalance(wallet.balanceMinutes, in: context)
        return take
    }

    /// Refund unused session minutes (floor already applied by caller). Also frees daily limit.
    @discardableResult
    func creditStorno(amountMinutes: Int, in context: ModelContext) -> PaymentResult {
        guard amountMinutes > 0, let wallet = fetchWallet(in: context) else {
            return PaymentResult(success: false, message: "Storno fehlgeschlagen", transactionId: nil, balanceAfter: balance(in: context), amountMinutes: amountMinutes)
        }
        let settings = settings(in: context)
        refreshDailyLimitIfNeeded(settings)
        let tx = LedgerTransaction(
            kind: .credit,
            amountMinutes: amountMinutes,
            status: .posted,
            source: .manual,
            note: "Storno Restzeit (\(amountMinutes) Min)"
        )
        context.insert(tx)
        wallet.balanceMinutes += amountMinutes
        wallet.updatedAt = .now
        settings.dailySpentMinutes = max(0, settings.dailySpentMinutes - amountMinutes)
        try? context.save()
        syncSharedBalance(wallet.balanceMinutes, in: context)
        return PaymentResult(
            success: true,
            message: "Storno +\(amountMinutes) Min",
            transactionId: tx.id,
            balanceAfter: wallet.balanceMinutes,
            amountMinutes: amountMinutes
        )
    }

    /// Writes the widget balance. Pass `streak` or a `context` to also publish the current streak.
    func syncSharedBalance(_ minutes: Int? = nil, streak: Int? = nil, in context: ModelContext? = nil) {
        let value = minutes ?? (context.map { balance(in: $0) } ?? TimepaySharedStore.balanceMinutes)
        TimepaySharedStore.balanceMinutes = value
        if let streak {
            TimepaySharedStore.streakCount = streak
        } else if let context {
            TimepaySharedStore.streakCount = settings(in: context).streakCount
        }
        WidgetCenter.shared.reloadAllTimelines()
        if let context {
            SmartAlertService.evaluate(in: context)
        }
    }

    func isTopUpLocked(in context: ModelContext) -> Bool {
        let s = settings(in: context)
        if s.topUpDisabled, s.topUpLockedUntil > 0, Date().timeIntervalSince1970 >= s.topUpLockedUntil {
            // Lock expired — allow enabling again from settings, keep flag until user turns on.
            return false
        }
        return s.isTopUpLocked
    }

    func lockTopUp(for duration: TopUpLockDuration, in context: ModelContext) {
        let s = settings(in: context)
        s.topUpDisabled = true
        s.topUpLockedUntil = Date().timeIntervalSince1970 + duration.seconds
        try? context.save()
    }

    /// Only clears the commitment lock after hard Reset — not a normal toggle.
    func factoryClearTopUpLock(in context: ModelContext) {
        let s = settings(in: context)
        s.topUpDisabled = false
        s.topUpLockedUntil = 0
        try? context.save()
    }

    func enableTopUpIfAllowed(in context: ModelContext) -> Bool {
        let s = settings(in: context)
        if s.topUpDisabled {
            if s.topUpLockedUntil > 0, Date().timeIntervalSince1970 >= s.topUpLockedUntil {
                s.topUpDisabled = false
                s.topUpLockedUntil = 0
                try? context.save()
                return true
            }
            return false
        }
        return true
    }

    func recentTransactions(in context: ModelContext, limit: Int = 20) -> [LedgerTransaction] {
        var descriptor = FetchDescriptor<LedgerTransaction>(
            sortBy: [SortDescriptor(\.createdAt, order: .reverse)]
        )
        descriptor.fetchLimit = limit
        return (try? context.fetch(descriptor)) ?? []
    }

    /// Resolves pasted name or `shortcuts://…?name=` / iCloud share text into a shortcut name.
    static func resolveShortcutName(from raw: String) -> String {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return "" }

        if let url = URL(string: trimmed),
           let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems,
           let name = items.first(where: { $0.name == "name" })?.value,
           !name.isEmpty {
            return name.removingPercentEncoding ?? name
        }

        // Paste like: shortcuts://run-shortcut?name=Meine%20Regel
        if let range = trimmed.range(of: "name=", options: .caseInsensitive) {
            let after = String(trimmed[range.upperBound...])
            let value = after.split(separator: "&").first.map(String.init) ?? after
            let decoded = value.removingPercentEncoding ?? value
            if !decoded.isEmpty { return decoded }
        }

        return trimmed
    }

    func unlockShortcutName(forMinutes minutes: Int, in context: ModelContext) -> String {
        let settings = settings(in: context)
        let raw = settings.unlockShortcut(forMinutes: minutes)
        let resolved = Self.resolveShortcutName(from: raw)
        if !resolved.isEmpty { return resolved }
        // Fallback: 5/10 use 1-min shortcut if not set separately.
        return Self.resolveShortcutName(from: settings.unlockShortcutName)
    }

    enum ShortcutLaunchResult: Equatable {
        case launched
        case skippedDisabled
        case missingName
        case failedURL
    }

    @discardableResult
    func openUnlockShortcut(forMinutes minutes: Int, in context: ModelContext) -> ShortcutLaunchResult {
        let settings = settings(in: context)
        guard settings.opensUnlockShortcut else { return .skippedDisabled }
        // After unlock, bounce to post-pay destination (TikTok etc.) instead of always suspending.
        let dest = PostPayDestination(rawValue: settings.postPayDestination) ?? .home
        let returnURL = dest == .home ? "timepay://home" : "timepay://postpay"
        return openShortcut(named: unlockShortcutName(forMinutes: minutes, in: context), returnURL: returnURL)
    }

    @discardableResult
    func openUnlockShortcut(named name: String) -> ShortcutLaunchResult {
        openShortcut(named: name, returnURL: "timepay://home")
    }

    @discardableResult
    func openLockShortcut(in context: ModelContext) -> ShortcutLaunchResult {
        let name = Self.resolveShortcutName(from: settings(in: context).lockShortcutName)
        // After Storno: reopen TIMEPAY and stay (do not suspend to SpringBoard).
        return openShortcut(named: name, returnURL: "timepay://storno")
    }

    /// Runs a Shortcuts.app shortcut via x-callback; `returnURL` nil = no bounce-back.
    @discardableResult
    func openShortcut(named name: String, returnToHome: Bool) -> ShortcutLaunchResult {
        openShortcut(named: name, returnURL: returnToHome ? "timepay://home" : nil)
    }

    @discardableResult
    func openShortcut(named name: String, returnURL: String?) -> ShortcutLaunchResult {
        let resolved = Self.resolveShortcutName(from: name)
        guard !resolved.isEmpty else { return .missingName }
        let encoded = resolved.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? resolved
        if let returnURL, !returnURL.isEmpty {
            let back = returnURL.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? returnURL
            let err = "timepay://shortcut-error".addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed)
                ?? "timepay://shortcut-error"
            let urlString =
                "shortcuts://x-callback-url/run-shortcut?name=\(encoded)&x-success=\(back)&x-cancel=\(back)&x-error=\(err)"
            guard let url = URL(string: urlString) else { return .failedURL }
            UIApplication.shared.open(url)
            return .launched
        } else {
            let urlString = "shortcuts://run-shortcut?name=\(encoded)"
            guard let url = URL(string: urlString) else { return .failedURL }
            UIApplication.shared.open(url)
            return .launched
        }
    }

    func cardNumber(in context: ModelContext) -> String {
        if let wallet = fetchWallet(in: context) {
            if wallet.cardNumber.isEmpty {
                wallet.cardNumber = WalletState.makeCardNumber()
                try? context.save()
            }
            return wallet.cardNumber
        }
        return WalletState.makeCardNumber()
    }

    /// Resets daily spent counter at local midnight. Returns true if the day rolled.
    @discardableResult
    func refreshDailyLimitIfNeeded(_ settings: AppSettings) -> Bool {
        let key = Self.dayKey(for: Date())
        if settings.dailySpentDayKey != key {
            settings.dailySpentDayKey = key
            settings.dailySpentMinutes = 0
            return true
        }
        return false
    }

    func todaySpent(in context: ModelContext) -> Int {
        let s = settings(in: context)
        if refreshDailyLimitIfNeeded(s) {
            try? context.save()
        }
        return s.dailySpentMinutes
    }

    func dailyRemaining(in context: ModelContext) -> Int {
        let s = settings(in: context)
        refreshDailyLimitIfNeeded(s)
        return max(0, s.effectiveDailyLimit() - s.dailySpentMinutes)
    }

    func dailyLimitToday(in context: ModelContext) -> Int {
        let s = settings(in: context)
        refreshDailyLimitIfNeeded(s)
        return s.effectiveDailyLimit()
    }

    static func dayKey(for date: Date) -> String {
        let f = DateFormatter()
        f.calendar = Calendar.current
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = .current
        f.dateFormat = "yyyy-MM-dd"
        return f.string(from: date)
    }

    func openShortcutsApp() {
        if let url = URL(string: "shortcuts://") {
            UIApplication.shared.open(url)
        }
    }

    // MARK: - Private

    private func fetchWallet(in context: ModelContext) -> WalletState? {
        var descriptor = FetchDescriptor<WalletState>()
        descriptor.fetchLimit = 1
        return try? context.fetch(descriptor).first
    }

    private func fetchSettings(in context: ModelContext) -> AppSettings? {
        var descriptor = FetchDescriptor<AppSettings>()
        descriptor.fetchLimit = 1
        return try? context.fetch(descriptor).first
    }

    private func isDuplicate(_ request: PaymentRequest, debounceSeconds: Int) -> Bool {
        let key = debounceKey(for: request)
        let map = UserDefaults.standard.dictionary(forKey: debounceDefaultsKey) as? [String: Double] ?? [:]
        if let last = map[key], Date().timeIntervalSince1970 - last < Double(debounceSeconds) {
            return true
        }
        return false
    }

    private func rememberDebounce(_ request: PaymentRequest) {
        let key = debounceKey(for: request)
        var map = UserDefaults.standard.dictionary(forKey: debounceDefaultsKey) as? [String: Double] ?? [:]
        map[key] = Date().timeIntervalSince1970
        // Prune old entries
        let cutoff = Date().timeIntervalSince1970 - 3600
        map = map.filter { $0.value >= cutoff }
        UserDefaults.standard.set(map, forKey: debounceDefaultsKey)
    }

    private func debounceKey(for request: PaymentRequest) -> String {
        if let requestId = request.requestId, !requestId.isEmpty {
            return "req:\(requestId)"
        }
        if let tagId = request.tagId, !tagId.isEmpty {
            return "tag:\(tagId):\(request.amountMinutes)"
        }
        return "amt:\(request.amountMinutes):\(request.source.rawValue)"
    }
}
