import ActivityKit
import BackgroundTasks
import Foundation
import UIKit

@MainActor
final class UnlockLiveActivityController {
    static let shared = UnlockLiveActivityController()
    static let bgTaskId = "com.timepay.app.endSession"

    private var current: Activity<UnlockSessionAttributes>?
    private var endTask: Task<Void, Never>?
    private var backgroundTask: UIBackgroundTaskIdentifier = .invalid

    static func registerBackgroundTask() {
        BGTaskScheduler.shared.register(forTaskWithIdentifier: bgTaskId, using: nil) { task in
            Task { @MainActor in
                await UnlockLiveActivityController.shared.endIfExpired(showFinished: true)
                (task as? BGAppRefreshTask)?.setTaskCompleted(success: true)
            }
        }
    }

    func start(minutes: Int, endDate: Date? = nil) {
        let mins = max(1, minutes)
        let end = endDate ?? Date().addingTimeInterval(TimeInterval(mins * 60) + ActiveSessionStore.startGraceSeconds)

        UnlockSessionNotifier.requestPermissionIfNeeded()
        UnlockSessionNotifier.scheduleThirtySecondWarning(minutes: mins, endDate: end)
        UnlockSessionNotifier.scheduleSessionEndCleanup(at: end)
        scheduleBGRefresh(around: end)

        guard ActivityAuthorizationInfo().areActivitiesEnabled else {
            scheduleNaturalEnd(at: end)
            return
        }

        let attributes = UnlockSessionAttributes(minutesPaid: mins)
        let state = UnlockSessionAttributes.ContentState(
            endDate: end,
            label: mins == 1 ? "1 Minute frei" : "\(mins) Minuten frei"
        )

        endTask?.cancel()
        if let current {
            Task { await current.end(nil, dismissalPolicy: .immediate) }
            self.current = nil
        }

        do {
            let activity = try Activity.request(
                attributes: attributes,
                content: .init(state: state, staleDate: end),
                pushType: nil
            )
            current = activity
            scheduleNaturalEnd(at: end)
        } catch {
            scheduleNaturalEnd(at: end)
        }
    }

    func stop(immediate: Bool = false) async {
        endTask?.cancel()
        endTask = nil
        endBackgroundTask()
        UnlockSessionNotifier.cancelPending()
        UnlockSessionNotifier.cancelSessionEndCleanup()
        await finishAllActivities(immediate: immediate)
        current = nil
    }

    /// Ends activities whose timer is over — safe to call from BG / launch.
    func endIfExpired(showFinished: Bool) async {
        let now = Date()
        var hadExpired = false
        for activity in Activity<UnlockSessionAttributes>.activities {
            if activity.content.state.endDate <= now.addingTimeInterval(0.5) {
                hadExpired = true
                if showFinished {
                    let finished = UnlockSessionAttributes.ContentState(endDate: now, label: "Zeit beendet")
                    await activity.update(.init(state: finished, staleDate: nil))
                    try? await Task.sleep(nanoseconds: 1_600_000_000)
                }
                await activity.end(
                    .init(state: .init(endDate: now, label: "Zeit beendet"), staleDate: nil),
                    dismissalPolicy: .immediate
                )
            }
        }
        if hadExpired || (current != nil && (current?.content.state.endDate ?? .distantFuture) <= now) {
            current = nil
            ActiveSessionStore.shared.expireNaturally()
            UnlockSessionNotifier.cancelPending()
            UnlockSessionNotifier.cancelSessionEndCleanup()
            endBackgroundTask()
        }
    }

    private func finishAllActivities(immediate: Bool) async {
        let now = Date()
        let final = UnlockSessionAttributes.ContentState(endDate: now, label: "Zeit beendet")
        let targets = Activity<UnlockSessionAttributes>.activities
        for activity in targets {
            if !immediate {
                await activity.update(.init(state: final, staleDate: nil))
            }
            let policy: ActivityUIDismissalPolicy = immediate ? .immediate : .after(.now + 2)
            await activity.end(.init(state: final, staleDate: nil), dismissalPolicy: policy)
        }
        if targets.isEmpty, let current {
            if !immediate {
                await current.update(.init(state: final, staleDate: nil))
            }
            let policy: ActivityUIDismissalPolicy = immediate ? .immediate : .after(.now + 2)
            await current.end(.init(state: final, staleDate: nil), dismissalPolicy: policy)
        }
    }

    private func scheduleNaturalEnd(at end: Date) {
        endTask?.cancel()
        let delay = max(0.15, end.timeIntervalSinceNow)
        beginBackgroundTask()
        endTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))
            guard !Task.isCancelled else {
                self.endBackgroundTask()
                return
            }
            // Show finished state briefly, then dismiss — works if process still alive.
            await self.presentFinishedThenDismiss()
            ActiveSessionStore.shared.expireNaturally()
            self.endBackgroundTask()
        }
    }

    private func presentFinishedThenDismiss() async {
        let now = Date()
        let finished = UnlockSessionAttributes.ContentState(endDate: now, label: "Zeit beendet")
        let activities = Activity<UnlockSessionAttributes>.activities
        if activities.isEmpty, let current {
            await current.update(.init(state: finished, staleDate: nil))
            try? await Task.sleep(nanoseconds: 1_800_000_000)
            await current.end(.init(state: finished, staleDate: nil), dismissalPolicy: .immediate)
            self.current = nil
            return
        }
        for activity in activities {
            await activity.update(.init(state: finished, staleDate: nil))
        }
        try? await Task.sleep(nanoseconds: 1_800_000_000)
        for activity in Activity<UnlockSessionAttributes>.activities {
            await activity.end(.init(state: finished, staleDate: nil), dismissalPolicy: .immediate)
        }
        current = nil
    }

    private func scheduleBGRefresh(around end: Date) {
        let request = BGAppRefreshTaskRequest(identifier: Self.bgTaskId)
        // Ask to run near session end (system may delay).
        request.earliestBeginDate = end.addingTimeInterval(-2)
        try? BGTaskScheduler.shared.submit(request)
    }

    private func beginBackgroundTask() {
        endBackgroundTask()
        backgroundTask = UIApplication.shared.beginBackgroundTask(withName: "timepay.sessionEnd") { [weak self] in
            Task { @MainActor in
                self?.endBackgroundTask()
            }
        }
    }

    private func endBackgroundTask() {
        guard backgroundTask != .invalid else { return }
        UIApplication.shared.endBackgroundTask(backgroundTask)
        backgroundTask = .invalid
    }
}
