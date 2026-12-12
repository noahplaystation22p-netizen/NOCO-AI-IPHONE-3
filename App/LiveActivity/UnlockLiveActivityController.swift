import ActivityKit
import Foundation

@MainActor
final class UnlockLiveActivityController {
    static let shared = UnlockLiveActivityController()

    private var current: Activity<UnlockSessionAttributes>?
    private var endTask: Task<Void, Never>?

    func start(minutes: Int) {
        let mins = max(1, minutes)
        let end = Date().addingTimeInterval(TimeInterval(mins * 60))

        UnlockSessionNotifier.requestPermissionIfNeeded()
        UnlockSessionNotifier.scheduleThirtySecondWarning(minutes: mins, endDate: end)

        guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }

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
            endTask = Task { @MainActor in
                let ns = UInt64(mins) * 60 * 1_000_000_000
                try? await Task.sleep(nanoseconds: ns)
                guard !Task.isCancelled else { return }
                await stop(immediate: true)
            }
        } catch {
            // Live Activities may be disabled — payment still works.
        }
    }

    func stop(immediate: Bool = false) async {
        endTask?.cancel()
        endTask = nil
        guard let current else { return }
        let final = UnlockSessionAttributes.ContentState(endDate: Date(), label: "Vorbei")
        let policy: ActivityUIDismissalPolicy = immediate ? .immediate : .after(.now + 1)
        await current.end(.init(state: final, staleDate: nil), dismissalPolicy: policy)
        self.current = nil
    }
}
