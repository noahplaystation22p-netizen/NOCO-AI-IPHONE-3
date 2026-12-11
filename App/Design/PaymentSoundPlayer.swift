import AVFoundation
import AudioToolbox
import Foundation

@MainActor
final class PaymentSoundPlayer {
    static let shared = PaymentSoundPlayer()

    private var player: AVAudioPlayer?

    func playSuccess() {
        guard let url = Bundle.main.url(forResource: "payment_success", withExtension: "wav") else {
            playSystemFallback()
            return
        }
        do {
            try AVAudioSession.sharedInstance().setCategory(.playback, mode: .default, options: [.mixWithOthers])
            try AVAudioSession.sharedInstance().setActive(true)
            player = try AVAudioPlayer(contentsOf: url)
            player?.volume = 1.0
            player?.prepareToPlay()
            player?.play()
        } catch {
            playSystemFallback()
        }
    }

    private func playSystemFallback() {
        // Bright mail-sent / confirm-ish system sounds as last resort
        AudioServicesPlaySystemSound(1110)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) {
            AudioServicesPlaySystemSound(1111)
        }
    }
}
