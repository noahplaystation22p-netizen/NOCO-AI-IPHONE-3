import Foundation
import SwiftData

/// Heavy home/launch work once per foreground session — not on every tab switch.
@MainActor
enum HomeSessionRefresh {
    private static let lastKey = "timepay.homeSession.lastRefresh"
    private static let minInterval: TimeInterval = 45

    static func runIfNeeded(in context: ModelContext, force: Bool = false) {
        let now = Date().timeIntervalSince1970
        let last = UserDefaults.standard.double(forKey: lastKey)
        if !force, last > 0, now - last < minInterval { return }

        ActiveSessionStore.shared.reloadFromDefaults()
        ActiveSessionStore.shared.cleanupExpiredSessions()
        _ = PaymentService.shared.todaySpent(in: context)
        PaymentService.shared.syncSharedBalance(in: context)
        _ = PaymentService.shared.settleExpiredAccountFreeze(in: context)
        PreBookingService.refreshStatuses(in: context)
        _ = SalaryService.applyIfNeeded(in: context)
        _ = StreakService.evaluateAndCreditIfNeeded(in: context)
        _ = CreditService.collectAvailable(in: context)
        _ = CreditService.processDailyState(in: context)
        CreditService.rescheduleCreditIfNeeded(in: context)
        ZeitvertragService.processOnLaunch(in: context)
        LifeGardenService.tickGrowth(in: context)
        _ = TimepayAutomation.applyDailyDonateIfNeeded(in: context)
        TimepayNotifier.rescheduleAllQuestReminders(in: context)
        IPAExpiryService.rescheduleReminders()

        UserDefaults.standard.set(now, forKey: lastKey)
    }

    /// Lightweight path when returning to Home within the same session.
    static func lightHomeAppear(in context: ModelContext) {
        ActiveSessionStore.shared.reloadFromDefaults()
        PaymentService.shared.syncSharedBalance(in: context)
    }
}
