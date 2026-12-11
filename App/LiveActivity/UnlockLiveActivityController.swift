import ActivityKit
import Foundation

@MainActor
final class UnlockLiveActivityController {
    static let shared = UnlockLiveActivityController()

    private var current: Activity<UnlockSessionAttributes>?
    private var endTask: Task<Void, Never>?

    func start(minutes: Int) {
        guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }

        let mins = max(1, minutes)
        let end = Date().addingTimeInterval(TimeInterval(mins * 60))
        let attributes = UnlockSessionAttributes(minutesPaid: mins)
        let state = UnlockSessionAttributes.ContentState(
            endDate: end,
            label: mins == 1 ? "1 Minute frei" : "\(mins) Minuten frei"
        )

        endTask?.cancel()
        // Replace any existing session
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
                await stop()
            }
        } catch {
            // Live Activities may be disabled in Settings — pay flow still works.
        }
    }

    func stop() async {
        endTask?.cancel()
        endTask = nil
        guard let current else { return }
        let final = UnlockSessionAttributes.ContentState(endDate: Date(), label: "Vorbei")
        await current.end(.init(state: final, staleDate: nil), dismissalPolicy: .after(.now + 2))
        self.current = nil
    }
}
