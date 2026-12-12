import CoreMotion
import SwiftUI

@MainActor
final class CardMotion: ObservableObject {
    @Published var pitch: Double = 0
    @Published var roll: Double = 0

    private let manager = CMMotionManager()

    func start() {
        guard manager.isDeviceMotionAvailable else { return }
        manager.deviceMotionUpdateInterval = 1.0 / 60.0
        manager.startDeviceMotionUpdates(to: .main) { [weak self] data, _ in
            guard let self, let attitude = data?.attitude else { return }
            // Direct follow — stronger pitch (fore/aft) and roll (side).
            let targetPitch = attitude.pitch.clamped(to: -1.0...1.0)
            let targetRoll = attitude.roll.clamped(to: -1.0...1.0)
            self.pitch = self.pitch * 0.35 + targetPitch * 0.65
            self.roll = self.roll * 0.35 + targetRoll * 0.65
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
