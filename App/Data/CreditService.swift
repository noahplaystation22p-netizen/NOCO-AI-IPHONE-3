import Foundation
import SwiftData

/// Time credit: borrow minutes now, repay at least 2× later — rate depends on creditworthiness.
@MainActor
enum CreditService {

    enum Tier: String, CaseIterable {
        case excellent
        case good
        case fair
        case poor
        case ineligible

        var title: String {
            switch self {
            case .excellent: return "Sehr kreditwürdig"
            case .good: return "Kreditwürdig"
            case .fair: return "Eingeschränkt"
            case .poor: return "Schwach"
            case .ineligible: return "Nicht kreditwürdig"
            }
        }

        /// Repayment multiplier — always ≥ 2.0 (100 % Zinsen minimum).
        var multiplier: Double {
            switch self {
            case .excellent: return 2.0
            case .good: return 2.25
            case .fair: return 2.5
            case .poor: return 3.0
            case .ineligible: return 0
            }
        }

        var interestPercent: Int {
            Int(((multiplier - 1.0) * 100).rounded())
        }

        var accentHint: String {
            switch self {
            case .excellent: return "Sparpolster & stabile Bilanz — Mindestzins 100 %."
            case .good: return "Solide Lage — etwas Aufschlag über dem Minimum."
            case .fair: return "Oft knappe Minuten — höherer Aufschlag."
            case .poor: return "Häufig unter 10 Min — teurer Kredit."
            case .ineligible: return "Kein Kredit: zu wenig Polster oder offene Schuld."
            }
        }
    }

    struct Assessment: Equatable {
        var score: Int
        var tier: Tier
        var savings: Int
        var balance: Int
        var lowBalanceDaysApprox: Int
        var explanation: [String]
        var eligible: Bool { tier != .ineligible }
    }

    struct Quote: Equatable {
        var principal: Int
        var repay: Int
        var interest: Int
        var tier: Tier
        var dueAt: Date
    }

    static func assessment(in context: ModelContext) -> Assessment {
        let settings = PaymentService.shared.settings(in: context)
        let balance = PaymentService.shared.balance(in: context)
        let savings = PaymentService.shared.savingsBalance(in: context)
        let openDebt = settings.creditRepayMinutes > 0

        var score = 40
        var lines: [String] = []

        // Savings cushion (0…35)
        let savingsPts = min(35, savings / 3)
        score += savingsPts - 10
        if savings >= 60 {
            lines.append("Sparkonto \(savings) Min stärkt deine Bonität.")
        } else if savings >= 20 {
            lines.append("Etwas auf dem Sparkonto (\(savings) Min) hilft.")
        } else {
            lines.append("Wenig Sparpolster (\(savings) Min) drückt die Bonität.")
        }

        // Current liquid balance (0…25)
        if balance >= 40 {
            score += 20
            lines.append("Aktuell \(balance) Min auf dem Hauptkonto — positiv.")
        } else if balance >= 15 {
            score += 10
            lines.append("Hauptkonto bei \(balance) Min — okay.")
        } else if balance >= 1 {
            score -= 5
            lines.append("Nur \(balance) Min flüssig — knapp.")
        } else {
            score -= 15
            lines.append("0 Min auf dem Konto — Kredit nur mit guter Historie.")
        }

        // Recent ledger: how often near-empty / net flow
        let recent = PaymentService.shared.recentTransactions(in: context, limit: 40)
        let credits = recent.filter { $0.kindValue == .credit }.reduce(0) { $0 + $1.amountMinutes }
        let debits = recent.filter { $0.kindValue == .debit }.reduce(0) { $0 + $1.amountMinutes }
        if credits > debits + 30 {
            score += 12
            lines.append("In letzter Zeit mehr Plus als Minus.")
        } else if debits > credits + 40 {
            score -= 12
            lines.append("Zuletzt eher viel ausgegeben.")
        }

        let tinyDebits = recent.filter { $0.kindValue == .debit && $0.amountMinutes <= 5 }.count
        let lowDays = min(14, tinyDebits / 2)
        if lowDays >= 6 {
            score -= 18
            lines.append("Oft sehr kleine Restbestände — wirkt wenig kreditwürdig.")
        } else if lowDays >= 3 {
            score -= 8
        }

        if openDebt {
            score = min(score, 20)
            lines.append("Offener Kredit muss zuerst zurückgezahlt werden.")
        }

        score = min(100, max(0, score))

        let tier: Tier
        if openDebt || (savings < 10 && balance < 5 && score < 45) {
            tier = .ineligible
        } else if score >= 78 {
            tier = .excellent
        } else if score >= 62 {
            tier = .good
        } else if score >= 48 {
            tier = .fair
        } else if score >= 32 {
            tier = .poor
        } else {
            tier = .ineligible
        }

        if tier == .ineligible, !openDebt {
            lines.append("Baue Sparguthaben auf oder halte öfter mehr als 10 Min.")
        }

        return Assessment(
            score: score,
            tier: tier,
            savings: savings,
            balance: balance,
            lowBalanceDaysApprox: lowDays,
            explanation: lines
        )
    }

    static func quote(principal: Int, in context: ModelContext) -> Quote? {
        let a = assessment(in: context)
        guard a.eligible, principal > 0 else { return nil }
        let repay = Int((Double(principal) * a.tier.multiplier).rounded(.up))
        let due = Calendar.current.date(byAdding: .day, value: 1, to: Date()) ?? Date().addingTimeInterval(86_400)
        return Quote(
            principal: principal,
            repay: max(principal * 2, repay),
            interest: max(principal, repay - principal),
            tier: a.tier,
            dueAt: due
        )
    }

    @discardableResult
    static func takeCredit(principal: Int, in context: ModelContext) -> PaymentResult {
        let settings = PaymentService.shared.settings(in: context)
        guard settings.creditRepayMinutes <= 0 else {
            return PaymentResult(
                success: false,
                message: "Zuerst offenen Kredit zurückzahlen",
                transactionId: nil,
                balanceAfter: PaymentService.shared.balance(in: context),
                amountMinutes: 0
            )
        }
        guard let q = quote(principal: principal, in: context) else {
            return PaymentResult(
                success: false,
                message: "Aktuell nicht kreditwürdig",
                transactionId: nil,
                balanceAfter: PaymentService.shared.balance(in: context),
                amountMinutes: 0
            )
        }
        let credited = PaymentService.shared.credit(
            amountMinutes: q.principal,
            note: "Kredit +\(q.principal) Min (zurück \(q.repay))",
            requestId: "credit-\(UUID().uuidString)",
            in: context
        )
        guard credited.success else { return credited }

        settings.creditPrincipalMinutes = q.principal
        settings.creditRepayMinutes = q.repay
        settings.creditOpenedAt = Date().timeIntervalSince1970
        settings.creditDueAt = q.dueAt.timeIntervalSince1970
        try? context.save()
        TimepayNotifier.scheduleCreditDue(at: q.dueAt, repay: q.repay)

        return PaymentResult(
            success: true,
            message: "+\(q.principal) Min Kredit · zurück \(q.repay) Min",
            transactionId: credited.transactionId,
            balanceAfter: credited.balanceAfter,
            amountMinutes: q.principal
        )
    }

    /// Preferentially repay outstanding credit from wallet balance.
    @discardableResult
    static func collectFromIncoming(amountMinutes: Int, in context: ModelContext) -> Int {
        PaymentService.shared.collectCreditRepayment(upTo: amountMinutes, in: context)
    }

    /// Auto-collect whatever is available toward the debt (e.g. on launch / salary).
    @discardableResult
    static func collectAvailable(in context: ModelContext) -> Int {
        let bal = PaymentService.shared.balance(in: context)
        return collectFromIncoming(amountMinutes: bal, in: context)
    }

    /// Refreshes the due-date notification when a debt is open, or cancels it when the debt is gone.
    /// An overdue debt is pinged once per process so repeated onAppear calls don't keep postponing it.
    private static var overdueCreditPingArmed = false

    static func rescheduleCreditIfNeeded(in context: ModelContext) {
        guard let debt = openDebt(in: context), debt.repay > 0 else {
            overdueCreditPingArmed = false
            TimepayNotifier.cancelCreditDue()
            return
        }
        let remaining = debt.due.timeIntervalSinceNow
        if remaining > 5 {
            overdueCreditPingArmed = false
            TimepayNotifier.scheduleCreditDue(at: debt.due, repay: debt.repay)
        } else if !overdueCreditPingArmed {
            overdueCreditPingArmed = true
            TimepayNotifier.scheduleCreditDue(at: Date().addingTimeInterval(3), repay: debt.repay)
        }
    }

    static func openDebt(in context: ModelContext) -> (principal: Int, repay: Int, due: Date)? {
        let s = PaymentService.shared.settings(in: context)
        guard s.creditRepayMinutes > 0 else { return nil }
        return (
            s.creditPrincipalMinutes,
            s.creditRepayMinutes,
            Date(timeIntervalSince1970: s.creditDueAt)
        )
    }
}
