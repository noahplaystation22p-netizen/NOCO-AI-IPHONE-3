import CoreMotion
import SwiftUI

@MainActor
final class CardMotion: ObservableObject {
    @Published var pitch: Double = 0
    @Published var roll: Double = 0

    /// Lazily created — shop previews must never allocate CoreMotion.
    private var manager: CMMotionManager?
    /// Typical phone tilt while holding — pitch is measured relative to this so the card stays mostly flat.
    private let restingPitch = 0.62

    func start() {
        let mgr = manager ?? CMMotionManager()
        manager = mgr
        guard mgr.isDeviceMotionAvailable else { return }
        mgr.deviceMotionUpdateInterval = 1.0 / 60.0
        mgr.startDeviceMotionUpdates(to: .main) { [weak self] data, _ in
            guard let self, let attitude = data?.attitude else { return }
            // Side tilt (roll): moderate. Fore/aft (pitch): tiny delta from resting hold.
            let rollTarget = attitude.roll.clamped(to: -0.7...0.7)
            let pitchDelta = (attitude.pitch - self.restingPitch).clamped(to: -0.2...0.2)
            self.roll = self.roll * 0.45 + rollTarget * 0.55
            self.pitch = self.pitch * 0.7 + pitchDelta * 0.3
        }
    }

    func stop() {
        manager?.stopDeviceMotionUpdates()
    }
}

private extension Double {
    func clamped(to range: ClosedRange<Double>) -> Double {
        min(max(self, range.lowerBound), range.upperBound)
    }
}
