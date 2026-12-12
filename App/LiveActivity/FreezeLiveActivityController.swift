import ActivityKit
import Foundation
import UIKit

@MainActor
final class FreezeLiveActivityController {
    static let shared = FreezeLiveActivityController()

    private var current: Activity<FreezeAccountAttributes>?
    private var endTask: Task<Void, Never>?
    private var backgroundTask: UIBackgroundTaskIdentifier = .invalid

    func start(reason: String, endDate: Date, bonusMinutes: Int = 0) {
        guard endDate.timeIntervalSinceNow > 5 else { return }
        guard ActivityAuthorizationInfo().areActivitiesEnabled else {
            scheduleNaturalEnd(at: endDate)
            return
        }

        let attributes = FreezeAccountAttributes(reason: reason)
        let state = FreezeAccountAttributes.ContentState(
            endDate: endDate,
            reason: reason,
            label: "Konto eingefroren",
            bonusMinutes: max(0, bonusMinutes)
        )

        endTask?.cancel()
        if let current {
            Task { await current.end(nil, dismissalPolicy: .immediate) }
            self.current = nil
        }

        do {
            let activity = try Activity.request(
                attributes: attributes,
                content: .init(state: state, staleDate: endDate),
                pushType: nil
            )
            current = activity
            scheduleNaturalEnd(at: endDate)
        } catch {
            scheduleNaturalEnd(at: endDate)
        }
    }

    func stop(immediate: Bool = false) async {
        endTask?.cancel()
        endTask = nil
        endBackgroundTask()
        let now = Date()
        let final = FreezeAccountAttributes.ContentState(
            endDate: now,
            reason: "",
            label: "Freeze beendet",
            bonusMinutes: 0
        )
        for activity in Activity<FreezeAccountAttributes>.activities {
            await activity.end(.init(state: final, staleDate: nil), dismissalPolicy: immediate ? .immediate : .after(.now + 1.5))
        }
        current = nil
    }

    func endIfExpired() async {
        let now = Date()
        var hadExpired = false
        for activity in Activity<FreezeAccountAttributes>.activities {
            if activity.content.state.endDate <= now.addingTimeInterval(0.5) {
                hadExpired = true
                await activity.end(
                    .init(state: .init(endDate: now, reason: "", label: "Freeze beendet", bonusMinutes: 0), staleDate: nil),
                    dismissalPolicy: .immediate
                )
            }
        }
        if hadExpired {
            current = nil
            endBackgroundTask()
        }
    }

    private func scheduleNaturalEnd(at end: Date) {
        endTask?.cancel()
        let delay = max(0.2, end.timeIntervalSinceNow)
        beginBackgroundTask()
        endTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))
            guard !Task.isCancelled else {
                self.endBackgroundTask()
                return
            }
            await self.stop(immediate: false)
            self.endBackgroundTask()
        }
    }

    private func beginBackgroundTask() {
        endBackgroundTask()
        backgroundTask = UIApplication.shared.beginBackgroundTask(withName: "timepay.freeze.end") { [weak self] in
            self?.endBackgroundTask()
        }
    }

    private func endBackgroundTask() {
        guard backgroundTask != .invalid else { return }
        UIApplication.shared.endBackgroundTask(backgroundTask)
        backgroundTask = .invalid
    }
}
