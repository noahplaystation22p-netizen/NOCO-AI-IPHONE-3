import Foundation
import SwiftData

@MainActor
enum PreBookingService {
    /// Refresh planned → redeemable / expired. Call on appear / foreground.
    static func refreshStatuses(in context: ModelContext) {
        let all = (try? context.fetch(FetchDescriptor<PreBooking>())) ?? []
        let now = Date().timeIntervalSince1970
        var changed = false
        for booking in all {
            switch booking.status {
            case .planned:
                if now >= booking.plannedStart {
                    if now <= booking.redeemDeadline {
                        booking.status = .redeemable
                        changed = true
                    } else {
                        booking.status = .expired
                        changed = true
                        TimepayNotifier.notifyPreBookingExpired(minutes: booking.minutesBooked)
                    }
                }
            case .redeemable:
                if now > booking.redeemDeadline {
                    booking.status = .expired
                    changed = true
                    TimepayNotifier.notifyPreBookingExpired(minutes: booking.minutesBooked)
                }
            default:
                break
            }
        }
        if changed { try? context.save() }
    }

    static func totalSavings(in context: ModelContext) -> Int {
        let all = (try? context.fetch(FetchDescriptor<PreBooking>())) ?? []
        return all.filter { $0.status == .redeemed || $0.status == .planned || $0.status == .redeemable }
            .reduce(0) { $0 + $1.savingsMinutes }
    }

    /// Purchase: debit paid price now; no unlock session.
    static func purchase(
        minutesBooked: Int,
        plannedStart: Date,
        in context: ModelContext
    ) -> (ok: Bool, message: String, booking: PreBooking?) {
        if let err = PreBookingPricing.validate(minutes: minutesBooked, start: plannedStart) {
            return (false, err, nil)
        }
        let paid = PreBookingPricing.paidPrice(for: minutesBooked)
        let spendable = PaymentService.shared.spendableBalance(in: context)
        guard spendable >= paid else {
            return (false, "Nicht genügend Guthaben (\(paid) Min nötig)", nil)
        }

        // Hard wallet blocks still apply to spending minutes.
        let settings = PaymentService.shared.settings(in: context)
        _ = PaymentService.shared.settleExpiredAccountFreeze(in: context)
        if settings.isAccountFrozen {
            return (false, "Konto eingefroren — keine Buchung möglich", nil)
        }
        if QuestPaymentGate.isBlocked(in: context) {
            return (false, QuestPaymentGate.blockMessage(in: context), nil)
        }
        if FreezeScheduleEngine.isScheduleFrozen(in: context) {
            return (false, "Zeitplan aktiv — keine Buchung möglich", nil)
        }

        let requestId = UUID().uuidString
        if PaymentService.shared.recentHasRequestIdPublic(requestId, in: context) {
            return (false, "Doppelbuchung verhindert", nil)
        }

        guard let wallet = PaymentService.shared.fetchWalletPublic(in: context) else {
            return (false, "Kein Zeitkonto", nil)
        }

        let tx = LedgerTransaction(
            kind: .debit,
            amountMinutes: paid,
            status: .posted,
            requestId: requestId,
            source: .manual,
            note: "PRE-BOOKING \(minutesBooked) Min (bezahlt \(paid))"
        )
        context.insert(tx)
        wallet.balanceMinutes -= paid
        wallet.updatedAt = .now
        PaymentService.shared.syncSharedBalance(wallet.balanceMinutes, in: context)

        let booking = PreBooking(
            minutesBooked: minutesBooked,
            paidPriceMinutes: paid,
            plannedStart: plannedStart,
            requestId: requestId
        )
        context.insert(booking)
        try? context.save()

        TimepayNotifier.schedulePreBookingAvailable(at: plannedStart, minutes: minutesBooked, bookingId: booking.id)
        return (true, "Gebucht — \(paid) Min abgebucht", booking)
    }

    /// Redeem already-paid booking into an unlock session. No second debit.
    static func redeem(_ booking: PreBooking, in context: ModelContext) -> (ok: Bool, message: String) {
        refreshStatuses(in: context)
        guard booking.status == .redeemable else {
            return (false, booking.status == .expired ? "Buchung verfallen" : "Noch nicht einlösbar")
        }

        let settings = PaymentService.shared.settings(in: context)
        _ = PaymentService.shared.settleExpiredAccountFreeze(in: context)
        if settings.isAccountFrozen {
            return (false, "Konto eingefroren — Einlösung gesperrt")
        }
        if FreezeScheduleEngine.isScheduleFrozen(in: context) {
            return (false, "Zeitplan aktiv — Einlösung gesperrt")
        }
        if ActiveSessionStore.shared.session?.isActive == true {
            return (false, "Es läuft bereits eine Session")
        }

        if settings.opensUnlockShortcut {
            let launch = PaymentService.shared.openUnlockShortcut(forMinutes: booking.minutesBooked, in: context)
            if launch == .missingName {
                booking.status = .failed
                booking.failureNote = "Unlock-Kurzbefehl fehlt"
                try? context.save()
                return (false, "Freischaltung fehlgeschlagen — Kurzbefehl fehlt. Keine Erstattung.")
            }
            if launch == .failedURL {
                booking.status = .failed
                booking.failureNote = "Shortcuts-URL fehlgeschlagen"
                try? context.save()
                return (false, "Freischaltung konnte nicht gestartet werden")
            }
        }

        let now = Date()
        booking.status = .redeemed
        booking.redeemedAt = now.timeIntervalSince1970
        booking.sessionStart = now.timeIntervalSince1970
        booking.sessionEnd = now.addingTimeInterval(TimeInterval(booking.minutesBooked * 60)).timeIntervalSince1970
        try? context.save()

        ActiveSessionStore.shared.start(minutes: booking.minutesBooked)
        return (true, "\(booking.minutesBooked) Min freigeschaltet")
    }
}

// Small accessors so PreBookingService can reuse PaymentService without widening everything.
extension PaymentService {
    func recentHasRequestIdPublic(_ requestId: String, in context: ModelContext) -> Bool {
        guard !requestId.isEmpty else { return false }
        return recentTransactions(in: context, limit: 40).contains { $0.requestId == requestId }
    }

    func fetchWalletPublic(in context: ModelContext) -> WalletState? {
        var d = FetchDescriptor<WalletState>()
        d.fetchLimit = 1
        return try? context.fetch(d).first
    }
}
