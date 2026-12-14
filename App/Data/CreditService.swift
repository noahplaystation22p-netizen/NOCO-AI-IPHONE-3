import Foundation
import SwiftData

/// Time credit: user picks term → rate from creditworthiness; overdue compounds daily; enforcement after 7 days.
@MainActor
enum CreditService {

    static let enforcementGraceDays = 7
    static let enforcementWalletFloor = 5
    static let offeredTermDays = [1, 2, 3, 5, 7, 14]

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

        /// Base repayment multiplier at 1-day term (always ≥ 2.0).
        var baseMultiplier: Double {
            switch self {
            case .excellent: return 2.0
            case .good: return 2.15
            case .fair: return 2.35
            case .poor: return 2.6
            case .ineligible: return 0
            }
        }

        /// Extra multiplier per day beyond the first (longer term = more expensive).
        var termSlopePerDay: Double {
            switch self {
            case .excellent: return 0.035
            case .good: return 0.05
            case .fair: return 0.075
            case .poor: return 0.11
            case .ineligible: return 0
            }
        }

        var interestPercent: Int {
            Int(((baseMultiplier - 1.0) * 100).rounded())
        }

        var accentHint: String {
            switch self {
            case .excellent: return "Kurze Laufzeit günstig — längere Fristen kosten mehr Zins."
            case .good: return "Solide Bonität — je später fällig, desto höher der Aufschlag."
            case .fair: return "Oft knapp — plane die Rückzahlung früh oder zahle früher."
            case .poor: return "Teurer Kredit: kurze Frist wählen oder vorher tilgen."
            case .ineligible: return "Offenen Kredit zuerst zurückzahlen."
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
        var termDays: Int
        var dueAt: Date
        var effectiveInterestPercent: Int
    }

    struct TimelineStep: Identifiable, Equatable {
        var id: String
        var title: String
        var subtitle: String
        var date: Date?
        var completed: Bool
        var warning: Bool
    }

    struct DebtStatus: Equatable {
        var principal: Int
        var repay: Int
        var baseRepay: Int
        var due: Date
        var opened: Date
        var termDays: Int
        var daysOverdue: Int
        var enforcementActive: Bool
        var accruingDaily: Bool
    }

    static func assessment(in context: ModelContext) -> Assessment {
        let settings = PaymentService.shared.settings(in: context)
        let balance = PaymentService.shared.balance(in: context)
        let savings = PaymentService.shared.savingsBalance(in: context)
        let openDebt = settings.creditRepayMinutes > 0

        var score = 40
        var lines: [String] = []

        let savingsPts = min(35, savings / 3)
        score += savingsPts - 10
        if savings >= 60 {
            lines.append("Sparkonto \(savings) Min stärkt deine Bonität.")
        } else if savings >= 20 {
            lines.append("Etwas auf dem Sparkonto (\(savings) Min) hilft.")
        } else {
            lines.append("Wenig Sparpolster (\(savings) Min) drückt die Bonität.")
        }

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
            lines.append("0 Min auf dem Konto — Kredit nur mit schlechterer Bonität.")
        }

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
        if openDebt {
            tier = .ineligible
        } else if score >= 78 {
            tier = .excellent
        } else if score >= 62 {
            tier = .good
        } else if score >= 48 {
            tier = .fair
        } else {
            tier = .poor
        }

        if !openDebt, tier == .poor {
            lines.append("Kredit möglich — aber höhere Zinsen und kürzere Fristen empfohlen.")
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

    static func multiplier(tier: Tier, termDays: Int) -> Double {
        let days = max(1, min(14, termDays))
        let extra = Double(days - 1) * tier.termSlopePerDay
        return max(2.0, tier.baseMultiplier + extra)
    }

    static func quote(principal: Int, termDays: Int, in context: ModelContext) -> Quote? {
        let a = assessment(in: context)
        guard a.eligible, principal > 0 else { return nil }
        let days = max(1, min(14, termDays))
        let mult = multiplier(tier: a.tier, termDays: days)
        let repay = Int((Double(principal) * mult).rounded(.up))
        let cal = Calendar.current
        let due = cal.date(byAdding: .day, value: days, to: Date()) ?? Date().addingTimeInterval(Double(days) * 86_400)
        let interest = max(0, repay - principal)
        let pct = Int(((mult - 1.0) * 100).rounded())
        return Quote(
            principal: principal,
            repay: max(principal * 2, repay),
            interest: max(principal, interest),
            tier: a.tier,
            termDays: days,
            dueAt: due,
            effectiveInterestPercent: pct
        )
    }

    static func quote(principal: Int, in context: ModelContext) -> Quote? {
        quote(principal: principal, termDays: 1, in: context)
    }

    @discardableResult
    static func takeCredit(principal: Int, termDays: Int, in context: ModelContext) -> PaymentResult {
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
        guard let q = quote(principal: principal, termDays: termDays, in: context) else {
            return PaymentResult(
                success: false,
                message: "Aktuell kein neuer Kredit möglich",
                transactionId: nil,
                balanceAfter: PaymentService.shared.balance(in: context),
                amountMinutes: 0
            )
        }
        let credited = PaymentService.shared.credit(
            amountMinutes: q.principal,
            note: "Kredit +\(q.principal) Min (fällig \(q.termDays)d · zurück \(q.repay))",
            requestId: "credit-\(UUID().uuidString)",
            in: context
        )
        guard credited.success else { return credited }

        settings.creditPrincipalMinutes = q.principal
        settings.creditRepayMinutes = q.repay
        settings.creditBaseRepayMinutes = q.repay
        settings.creditTermDays = q.termDays
        settings.creditOpenedAt = Date().timeIntervalSince1970
        settings.creditDueAt = q.dueAt.timeIntervalSince1970
        settings.creditEnforcementActive = false
        settings.creditLastPenaltyDayKey = ""
        settings.creditLastEnforcementDayKey = ""
        try? context.save()

        TimepayNotifier.scheduleCreditReminders(dueAt: q.dueAt, repay: q.repay)

        return PaymentResult(
            success: true,
            message: "+\(q.principal) Min · bis \(q.dueAt.formatted(date: .abbreviated, time: .omitted)) \(q.repay) Min",
            transactionId: credited.transactionId,
            balanceAfter: credited.balanceAfter,
            amountMinutes: q.principal
        )
    }

    @discardableResult
    static func takeCredit(principal: Int, in context: ModelContext) -> PaymentResult {
        takeCredit(principal: principal, termDays: 1, in: context)
    }

    // MARK: - Daily processing

    /// Call on app launch / home appear — overdue interest + enforcement.
    @discardableResult
    static func processDailyState(in context: ModelContext) -> String? {
        let settings = PaymentService.shared.settings(in: context)
        guard settings.creditRepayMinutes > 0 else { return nil }

        let todayKey = AppDayClock.dayKey(for: Date(), resetHour: 0)
        var messages: [String] = []

        let due = Date(timeIntervalSince1970: settings.creditDueAt)
        let overdueDays = calendarDaysOverdue(since: due)

        if overdueDays > 0, settings.creditLastPenaltyDayKey != todayKey {
            let bump = overduePenaltyMinutes(settings: settings)
            if bump > 0 {
                settings.creditRepayMinutes += bump
                messages.append("Verzugszins +\(bump) Min")
            }
            settings.creditLastPenaltyDayKey = todayKey
        }

        if overdueDays >= enforcementGraceDays {
            settings.creditEnforcementActive = true
            if settings.creditLastEnforcementDayKey != todayKey {
                let taken = PaymentService.shared.enforceCreditCollection(
                    walletFloor: enforcementWalletFloor,
                    in: context
                )
                if taken > 0 {
                    messages.append("Zwangsvollstreckung −\(taken) Min")
                }
                settings.creditLastEnforcementDayKey = todayKey
            }
        }

        try? context.save()
        rescheduleCreditIfNeeded(in: context)
        return messages.isEmpty ? nil : messages.joined(separator: " · ")
    }

    private static func overduePenaltyMinutes(settings: AppSettings) -> Int {
        let principal = max(1, settings.creditPrincipalMinutes)
        let owed = settings.creditRepayMinutes
        // ~6 % of outstanding + 2 % of principal, at least 1 minute.
        let bump = Int((Double(owed) * 0.06 + Double(principal) * 0.02).rounded(.up))
        return max(1, bump)
    }

    private static func calendarDaysOverdue(since due: Date) -> Int {
        let cal = Calendar.current
        let startDue = cal.startOfDay(for: due)
        let startToday = cal.startOfDay(for: Date())
        let diff = cal.dateComponents([.day], from: startDue, to: startToday).day ?? 0
        if diff == 0, Date() > due { return 1 }
        return max(0, diff)
    }

    @discardableResult
    static func collectFromIncoming(amountMinutes: Int, in context: ModelContext) -> Int {
        PaymentService.shared.collectCreditRepayment(upTo: amountMinutes, in: context)
    }

    @discardableResult
    static func collectAvailable(in context: ModelContext) -> Int {
        let bal = PaymentService.shared.balance(in: context)
        return collectFromIncoming(amountMinutes: bal, in: context)
    }

    private static var overdueCreditPingArmed = false

    static func rescheduleCreditIfNeeded(in context: ModelContext) {
        guard let debt = debtStatus(in: context), debt.repay > 0 else {
            overdueCreditPingArmed = false
            TimepayNotifier.cancelCreditReminders()
            return
        }
        let remaining = debt.due.timeIntervalSinceNow
        if remaining > 5 {
            overdueCreditPingArmed = false
            TimepayNotifier.scheduleCreditReminders(dueAt: debt.due, repay: debt.repay)
        } else if !overdueCreditPingArmed {
            overdueCreditPingArmed = true
            TimepayNotifier.notifyCreditOverdue(repay: debt.repay)
        }
    }

    static func debtStatus(in context: ModelContext) -> DebtStatus? {
        let s = PaymentService.shared.settings(in: context)
        guard s.creditRepayMinutes > 0 else { return nil }
        let due = Date(timeIntervalSince1970: s.creditDueAt)
        let opened = Date(timeIntervalSince1970: s.creditOpenedAt)
        let overdue = calendarDaysOverdue(since: due)
        return DebtStatus(
            principal: s.creditPrincipalMinutes,
            repay: s.creditRepayMinutes,
            baseRepay: s.creditBaseRepayMinutes > 0 ? s.creditBaseRepayMinutes : s.creditRepayMinutes,
            due: due,
            opened: opened,
            termDays: max(1, s.creditTermDays),
            daysOverdue: overdue,
            enforcementActive: s.creditEnforcementActive || overdue >= enforcementGraceDays,
            accruingDaily: overdue > 0
        )
    }

    static func openDebt(in context: ModelContext) -> (principal: Int, repay: Int, due: Date)? {
        guard let d = debtStatus(in: context) else { return nil }
        return (d.principal, d.repay, d.due)
    }

    static func timeline(in context: ModelContext) -> [TimelineStep] {
        guard let d = debtStatus(in: context) else { return [] }
        let cal = Calendar.current
        let enforcementStart = cal.date(byAdding: .day, value: enforcementGraceDays, to: cal.startOfDay(for: d.due))

        var steps: [TimelineStep] = [
            TimelineStep(
                id: "taken",
                title: "Aufgenommen",
                subtitle: "+\(d.principal) Min · Laufzeit \(d.termDays) Tag(e)",
                date: d.opened,
                completed: true,
                warning: false
            ),
            TimelineStep(
                id: "due",
                title: d.daysOverdue > 0 ? "Fällig (überfällig)" : "Fällig",
                subtitle: "Geplant: \(d.baseRepay) Min zurück",
                date: d.due,
                completed: d.daysOverdue == 0 && Date() >= d.due,
                warning: d.daysOverdue > 0 && d.daysOverdue < enforcementGraceDays
            )
        ]

        if d.daysOverdue > 0 {
            steps.append(
                TimelineStep(
                    id: "penalty",
                    title: "Tägliche Verzugszinsen",
                    subtitle: d.daysOverdue == 1 ? "Seit gestern teurer" : "Seit \(d.daysOverdue) Tagen",
                    date: Date(),
                    completed: false,
                    warning: true
                )
            )
        }

        if let enforcementStart {
            steps.append(
                TimelineStep(
                    id: "enforce",
                    title: "Zwangsvollstreckung",
                    subtitle: "Ab dann täglich Abbuchung — es bleiben \(enforcementWalletFloor) Min",
                    date: enforcementStart,
                    completed: d.enforcementActive,
                    warning: !d.enforcementActive && d.daysOverdue > 0
                )
            )
        }

        steps.append(
            TimelineStep(
                id: "paid",
                title: "Getilgt",
                subtitle: "Noch \(d.repay) Min offen",
                date: nil,
                completed: false,
                warning: false
            )
        )
        return steps
    }

    static func clearCreditMetadata(_ settings: AppSettings) {
        settings.creditPrincipalMinutes = 0
        settings.creditRepayMinutes = 0
        settings.creditBaseRepayMinutes = 0
        settings.creditTermDays = 1
        settings.creditOpenedAt = 0
        settings.creditDueAt = 0
        settings.creditEnforcementActive = false
        settings.creditLastPenaltyDayKey = ""
        settings.creditLastEnforcementDayKey = ""
    }
}