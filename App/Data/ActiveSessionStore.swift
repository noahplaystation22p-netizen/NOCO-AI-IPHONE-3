import Foundation
import SwiftData
import WidgetKit

struct ActiveSession: Equatable {
    var endDate: Date
    var minutesPaid: Int
    var startedAt: Date

    var remaining: TimeInterval { max(0, endDate.timeIntervalSinceNow) }
    var remainingFullMinutes: Int { Int(floor(remaining / 60.0)) }
    var isActive: Bool { endDate > Date() }
}

@MainActor
final class ActiveSessionStore: ObservableObject {
    static let shared = ActiveSessionStore()

    @Published private(set) var session: ActiveSession?

    private let endKey = "timepay.session.end"
    private let paidKey = "timepay.session.paid"
    private let startKey = "timepay.session.start"

    init() {
        reloadFromDefaults()
    }

    func reloadFromDefaults() {
        let endT = UserDefaults.standard.double(forKey: endKey)
        guard endT > 0 else {
            session = nil
            return
        }
        let end = Date(timeIntervalSince1970: endT)
        if end <= Date() {
            clearLocal()
            return
        }
        session = ActiveSession(
            endDate: end,
            minutesPaid: UserDefaults.standard.integer(forKey: paidKey),
            startedAt: Date(timeIntervalSince1970: UserDefaults.standard.double(forKey: startKey))
        )
    }

    /// Extra seconds so the countdown doesn't feel "already nearly done" right after pay.
    static let startGraceSeconds: TimeInterval = 4

    func start(minutes: Int) {
        let mins = max(1, minutes)
        let start = Date()
        let end = start.addingTimeInterval(TimeInterval(mins * 60) + Self.startGraceSeconds)
        session = ActiveSession(endDate: end, minutesPaid: mins, startedAt: start)
        UserDefaults.standard.set(end.timeIntervalSince1970, forKey: endKey)
        UserDefaults.standard.set(mins, forKey: paidKey)
        UserDefaults.standard.set(start.timeIntervalSince1970, forKey: startKey)

        TimepaySharedStore.sessionEndDate = end
        TimepaySharedStore.sessionMinutesPaid = mins
        WidgetCenter.shared.reloadAllTimelines()

        UnlockLiveActivityController.shared.start(minutes: mins, endDate: end)
    }

    /// Session ended by timer — no refund.
    func expireNaturally() {
        clearLocal()
        WidgetCenter.shared.reloadAllTimelines()
    }

    /// Call on launch / foreground to clear stuck 0:00 Live Activities.
    func cleanupExpiredSessions() {
        let endT = UserDefaults.standard.double(forKey: endKey)
        if endT > 0, Date(timeIntervalSince1970: endT) <= Date() {
            clearLocal()
            WidgetCenter.shared.reloadAllTimelines()
        }
        Task {
            await UnlockLiveActivityController.shared.endIfExpired(showFinished: true)
        }
    }

    enum StornoOutcome: Equatable {
        case credited(Int)
        case tooLittleRemaining
        case noSession
    }

    /// Cancels session; credits floor(remaining minutes) if ≥ 1.
    @discardableResult
    func cancel(in context: ModelContext) async -> StornoOutcome {
        reloadFromDefaults()
        guard let active = session, active.isActive else {
            clearLocal()
            await UnlockLiveActivityController.shared.stop(immediate: true)
            WidgetCenter.shared.reloadAllTimelines()
            return .noSession
        }

        let full = active.remainingFullMinutes
        await UnlockLiveActivityController.shared.stop(immediate: true)
        clearLocal()
        WidgetCenter.shared.reloadAllTimelines()

        // Re-lock via configured Kurzbefehl (Jomo / Screen Time).
        let lockResult = PaymentService.shared.openLockShortcut(in: context)
        if lockResult == .missingName {
            // Persist a one-shot flag so UI can toast — RootView also handles x-error.
            UserDefaults.standard.set(true, forKey: "timepay.lock.missing")
        }

        guard full >= 1 else { return .tooLittleRemaining }

        _ = PaymentService.shared.creditStorno(amountMinutes: full, in: context)
        TimepaySharedStore.balanceMinutes = PaymentService.shared.balance(in: context)
        WidgetCenter.shared.reloadAllTimelines()
        return .credited(full)
    }

    private func clearLocal() {
        session = nil
        UserDefaults.standard.removeObject(forKey: endKey)
        UserDefaults.standard.removeObject(forKey: paidKey)
        UserDefaults.standard.removeObject(forKey: startKey)
        TimepaySharedStore.clearSession()
    }
}
