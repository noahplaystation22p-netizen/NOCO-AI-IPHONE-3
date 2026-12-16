import AVFoundation
import Foundation
import UIKit

/// Detects hardware volume taps via AVAudioSession outputVolume KVO.
@MainActor
final class VolumeButtonMonitor: ObservableObject {
    enum Event {
        case doubleVolumeUp
        case doubleVolumeDown
    }

    var onEvent: ((Event) -> Void)?
    /// Max gap between the two presses (seconds). Default ~0.9 — not ultra-strict.
    var doubleTapWindow: TimeInterval = 0.9

    private var observation: NSKeyValueObservation?
    private var lastVolume: Float = AVAudioSession.sharedInstance().outputVolume
    private var upTimestamps: [Date] = []
    private var downTimestamps: [Date] = []
    private var silentPlayer: AVAudioPlayer?
    private var isRunning = false

    func start(window: TimeInterval? = nil) {
        if let window { doubleTapWindow = window }
        guard !isRunning else { return }
        isRunning = true
        activateSession()
        keepSessionAlive()
        // Remember user volume, then park mid-range so both Lauter and Leiser produce deltas.
        PayVolumeCoordinator.captureBeforePay()
        SystemVolume.center()
        lastVolume = 0.5
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) { [weak self] in
            self?.lastVolume = AVAudioSession.sharedInstance().outputVolume
        }

        observation = AVAudioSession.sharedInstance().observe(\.outputVolume, options: [.new]) { [weak self] _, change in
            guard let self, let newValue = change.newValue else { return }
            Task { @MainActor in
                self.handleVolumeChange(newValue)
            }
        }
    }

    func stop() {
        isRunning = false
        observation?.invalidate()
        observation = nil
        silentPlayer?.stop()
        silentPlayer = nil
        upTimestamps.removeAll()
        downTimestamps.removeAll()
    }

    private func handleVolumeChange(_ newValue: Float) {
        let delta = newValue - lastVolume
        lastVolume = newValue
        guard abs(delta) > 0.0005 else { return }

        let now = Date()
        if delta > 0 {
            upTimestamps.append(now)
            upTimestamps = upTimestamps.filter { now.timeIntervalSince($0) <= doubleTapWindow }
            if upTimestamps.count >= 2 {
                upTimestamps.removeAll()
                downTimestamps.removeAll()
                PaymentHaptics.rigid()
                onEvent?(.doubleVolumeUp)
                recenterSoon()
            }
        } else {
            downTimestamps.append(now)
            downTimestamps = downTimestamps.filter { now.timeIntervalSince($0) <= doubleTapWindow }
            if downTimestamps.count >= 2 {
                downTimestamps.removeAll()
                upTimestamps.removeAll()
                PaymentHaptics.warning()
                onEvent?(.doubleVolumeDown)
                recenterSoon()
            }
        }

        if newValue <= 0.04 || newValue >= 0.96 {
            recenterSoon()
        }
    }

    private func recenterSoon() {
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) {
            SystemVolume.center()
            self.lastVolume = 0.5
        }
    }

    private func activateSession() {
        do {
            try AVAudioSession.sharedInstance().setActive(false)
            try AVAudioSession.sharedInstance().setCategory(.ambient, mode: .default, options: [.mixWithOthers])
            try AVAudioSession.sharedInstance().setActive(true)
        } catch {}
    }

    private func keepSessionAlive() {
        let url = Bundle.main.url(forResource: "silent_keepalive", withExtension: "wav")
            ?? Bundle.main.url(forResource: "payment_success", withExtension: "wav")
        guard let url else { return }
        do {
            silentPlayer = try AVAudioPlayer(contentsOf: url)
            silentPlayer?.volume = 0.001
            silentPlayer?.numberOfLoops = -1
            silentPlayer?.prepareToPlay()
            silentPlayer?.play()
        } catch {}
    }
}
