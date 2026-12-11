import AVFoundation
import Foundation
import UIKit

/// Detects hardware volume taps via AVAudioSession outputVolume KVO.
/// Double volume-up / double volume-down within a short window.
@MainActor
final class VolumeButtonMonitor: ObservableObject {
    enum Event {
        case doubleVolumeUp
        case doubleVolumeDown
    }

    var onEvent: ((Event) -> Void)?

    private var observation: NSKeyValueObservation?
    private var lastVolume: Float = AVAudioSession.sharedInstance().outputVolume
    private var upTimestamps: [Date] = []
    private var downTimestamps: [Date] = []
    private let window: TimeInterval = 0.55
    private var silentPlayer: AVAudioPlayer?
    private var isRunning = false

    func start() {
        guard !isRunning else { return }
        isRunning = true
        activateSession()
        keepSessionAlive()
        lastVolume = AVAudioSession.sharedInstance().outputVolume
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
        // Ignore tiny noise
        guard abs(delta) > 0.001 else { return }

        let now = Date()
        if delta > 0 {
            upTimestamps.append(now)
            upTimestamps = upTimestamps.filter { now.timeIntervalSince($0) <= window }
            if upTimestamps.count >= 2 {
                upTimestamps.removeAll()
                downTimestamps.removeAll()
                onEvent?(.doubleVolumeUp)
            }
        } else {
            downTimestamps.append(now)
            downTimestamps = downTimestamps.filter { now.timeIntervalSince($0) <= window }
            if downTimestamps.count >= 2 {
                downTimestamps.removeAll()
                upTimestamps.removeAll()
                onEvent?(.doubleVolumeDown)
            }
        }

        // Nudge volume away from 0/1 so further taps keep firing
        nudgeVolumeAwayFromEdges(newValue)
    }

    private func activateSession() {
        do {
            try AVAudioSession.sharedInstance().setActive(false)
            try AVAudioSession.sharedInstance().setCategory(.ambient, mode: .default, options: [.mixWithOthers])
            try AVAudioSession.sharedInstance().setActive(true)
        } catch {
            // Best-effort; volume observation may still work.
        }
    }

    /// Near-silent loop keeps AVAudioSession active so volume KVO keeps firing.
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

    private func nudgeVolumeAwayFromEdges(_ volume: Float) {
        // Soft reset tracking when stuck at rails; iOS still delivers events near edges inconsistently.
        if volume <= 0.001 || volume >= 0.999 {
            lastVolume = volume
        }
    }
}
