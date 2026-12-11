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
            try AVAudioSession.sharedInstance().setCategory(.ambient, mode: .default)
            try AVAudioSession.sharedInstance().setActive(true)
            player = try AVAudioPlayer(contentsOf: url)
            player?.prepareToPlay()
            player?.play()
        } catch {
            playSystemFallback()
        }
    }

    private func playSystemFallback() {
        AudioServicesPlaySystemSound(1109)
    }
}
