import Foundation

/// Pauses the single global snow TimelineView while heavy sheets (e.g. card shop) are open.
@MainActor
final class WinterSnowController: ObservableObject {
    static let shared = WinterSnowController()

    @Published var paused = false

    func pause() { paused = true }
    func resume() { paused = false }
}
