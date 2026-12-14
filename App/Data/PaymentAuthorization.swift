import Foundation
import SwiftData

enum PayBlockReason: Equatable {
    case accountFrozen(String)
    case scheduleFrozen(String)
    case mustDoQuests([String])
    case paymentCooldown(Date)
    case adaptivePayLock(Date, stage: Int)
    case coolingRequired(waitSeconds: Int)
    case reservationActive
    case insufficientFunds
    case dailyLimit
    case settingsLocked
}

struct PayGateResult: Equatable {
    var allowed: Bool
    var message: String
    var block: PayBlockReason?
    var coolingWaitSeconds: Int

    static func ok(coolingWait: Int = 0) -> PayGateResult {
        PayGateResult(allowed: coolingWait == 0, message: coolingWait == 0 ? "OK" : "Cooling Period", block: coolingWait > 0 ? .coolingRequired(waitSeconds: coolingWait) : nil, coolingWaitSeconds: coolingWait)
    }

    static func blocked(_ reason: PayBlockReason, message: String) -> PayGateResult {
        PayGateResult(allowed: false, message: message, block: reason, coolingWaitSeconds: 0)
    }
}

/// Central payout authorization — every pay entry point must consult this.
@MainActor
enum PaymentAuthorization {
    /// Hard blocks only (freeze / schedule / cooldown / funds / limit). Cooling is reported separately.
    static func evaluatePayout(amountMinutes: Int, in context: ModelContext, ignoreCooling: Bool = false) -> PayGateResult {
        let amount = amountMinutes
        let settings = PaymentService.shared.settings(in: context)
        _ = PaymentService.shared.settleExpiredAccountFreeze(in: context)
        _ = settings.clearPaymentCooldownIfExpired()
        _ = AdaptivePayLock.clearExpired(settings: settings)
        AdaptivePayLock.refreshWindow(settings: settings)
        _ = settings.clearGlobalGuardIfExpired()
        try? context.save()

        if settings.isAccountFrozen {
            let reason = settings.accountFreezeReason.isEmpty ? "Konto eingefroren" : settings.accountFreezeReason
            return .blocked(.accountFrozen(reason), message: "Konto eingefroren — \(reason)")
        }

        if let schedule = FreezeScheduleEngine.activeSchedule(in: context) {
            return .blocked(.scheduleFrozen(schedule.title), message: "Zeitplan „\(schedule.title)“ — keine Auszahlung")
        }

        let mustDo = QuestPaymentGate.titles(in: context)
        if !mustDo.isEmpty {
            return .blocked(.mustDoQuests(mustDo), message: QuestPaymentGate.blockMessage(in: context))
        }

        // Prefer the later of fixed cooldown vs adaptive lock so both always apply.
        let fixedUntil = settings.paymentCooldownEndDate
        let adaptive = AdaptivePayLock.status(settings: settings)
        if let aUntil = adaptive.lockedUntil, let fUntil = fixedUntil {
            if aUntil >= fUntil {
                return .blocked(
                    .adaptivePayLock(aUntil, stage: adaptive.strikeCount),
                    message: "Adaptive Sperre noch \(PaymentService.lockLabel(adaptive.remainingSeconds)) (Stufe \(adaptive.strikeCount))"
                )
            }
            return .blocked(.paymentCooldown(fUntil), message: "Payment Cooldown bis \(fUntil.formatted(date: .omitted, time: .shortened))")
        }
        if let aUntil = adaptive.lockedUntil {
            return .blocked(
                .adaptivePayLock(aUntil, stage: adaptive.strikeCount),
                message: "Adaptive Sperre noch \(PaymentService.lockLabel(adaptive.remainingSeconds)) (Stufe \(adaptive.strikeCount))"
            )
        }
        if let fUntil = fixedUntil {
            return .blocked(.paymentCooldown(fUntil), message: "Payment Cooldown bis \(fUntil.formatted(date: .omitted, time: .shortened))")
        }

        let spendable = PaymentService.shared.spendableBalance(in: context)
        if amount > spendable {
            return .blocked(.insufficientFunds, message: "Nicht genügend Guthaben")
        }

        PaymentService.shared.refreshDailyLimitIfNeeded(settings)
        let remainingToday = max(0, settings.effectiveDailyLimit() - settings.dailySpentMinutes)
        if amount > remainingToday {
            return .blocked(.dailyLimit, message: "Tageslimit erreicht")
        }

        if !ignoreCooling {
            PaymentService.shared.reconcileCoolingReservations(in: context)

            if let active = activeReservation(in: context) {
                if active.amountMinutes == amount {
                    let remaining = max(0, Int(ceil(active.readyAt - Date().timeIntervalSince1970)))
                    if remaining > 0 {
                        return .ok(coolingWait: remaining)
                    }
                    // Ready — UI should finish this reservation; block starting a duplicate.
                    return .blocked(.reservationActive, message: "Cooling bereit — jetzt bestätigen")
                }
                // Different amount: drop the orphaned reservation so a new pay can start.
                _ = PaymentService.shared.cancelCoolingReservation(active, in: context)
            }

            let wait = coolingWait(for: amount, in: context)
            if wait > 0 {
                return .ok(coolingWait: wait)
            }
        }

        return .ok()
    }

    /// Wait seconds for `amount`. Never silently picks a shorter bracket.
    static func coolingWait(for amount: Int, in context: ModelContext) -> Int {
        let rules = ((try? context.fetch(FetchDescriptor<CoolingRule>(sortBy: [SortDescriptor(\.amountMinutes)]))) ?? [])
        guard !rules.isEmpty else { return 0 }

        if let exact = rules.first(where: { $0.amountMinutes == amount }) {
            return exact.waitSeconds
        }
        // Highest bracket ≤ amount
        let lower = rules.filter { $0.amountMinutes <= amount }
        if let best = lower.max(by: { $0.amountMinutes < $1.amountMinutes }) {
            return best.waitSeconds
        }
        // Amount below all brackets → use the smallest bracket (stricter / never shorter than configured floor)
        if let first = rules.first {
            return first.waitSeconds
        }
        return 0
    }

    static func hasActiveReservation(in context: ModelContext) -> Bool {
        let pending = (try? context.fetch(FetchDescriptor<PendingCoolingPayment>())) ?? []
        return pending.contains(where: \.isActive)
    }

    static func activeReservation(in context: ModelContext) -> PendingCoolingPayment? {
        let pending = (try? context.fetch(FetchDescriptor<PendingCoolingPayment>())) ?? []
        return pending.first(where: \.isActive)
    }

    static func assertSettingsEditable(in context: ModelContext) -> (ok: Bool, message: String) {
        let s = PaymentService.shared.settings(in: context)
        if s.clearGlobalGuardIfExpired() { try? context.save() }
        if s.isGlobalGuardActive {
            if let until = s.globalGuardEndDate {
                return (false, "Änderungsschutz aktiv bis \(until.formatted(date: .abbreviated, time: .shortened))")
            }
            return (false, "Änderungsschutz aktiv")
        }
        return (true, "")
    }

    /// Global Guard + optional Zeitvertrag lock for a settings surface.
    static func assertSettingsEditable(
        _ contractKey: ZeitvertragLockKey?,
        in context: ModelContext
    ) -> (ok: Bool, message: String) {
        let base = assertSettingsEditable(in: context)
        if !base.ok { return base }
        if let contractKey {
            return ZeitvertragService.assertAllowsEdit(contractKey, in: context)
        }
        return (true, "")
    }
}
