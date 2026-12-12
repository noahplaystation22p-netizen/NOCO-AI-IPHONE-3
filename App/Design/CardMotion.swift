import CoreMotion
import SwiftUI

@MainActor
final class CardMotion: ObservableObject {
    @Published var pitch: Double = 0
    @Published var roll: Double = 0

    private let manager = CMMotionManager()

    func start() {
        guard manager.isDeviceMotionAvailable else { return }
        manager.deviceMotionUpdateInterval = 1 / 30
        manager.startDeviceMotionUpdates(to: .main) { [weak self] data, _ in
            guard let self, let attitude = data?.attitude else { return }
            // Soft follow
            self.pitch = attitude.pitch.clamped(to: -0.6...0.6)
            self.roll = attitude.roll.clamped(to: -0.6...0.6)
        }
    }

    func stop() {
        manager.stopDeviceMotionUpdates()
    }
}

private extension Double {
    func clamped(to range: ClosedRange<Double>) -> Double {
        min(max(self, range.lowerBound), range.upperBound)
    }
}
