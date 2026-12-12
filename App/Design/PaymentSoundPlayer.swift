import AVFoundation
import AudioToolbox
import Foundation

@MainActor
final class PaymentSoundPlayer {
    static let shared = PaymentSoundPlayer()

    private var player: AVAudioPlayer?

    func playSuccess() {
        playResource("payment_success") {
            // Soft rising chime — more “paid” than a blunt system ping.
            AudioServicesPlaySystemSound(1109)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.11) {
                AudioServicesPlaySystemSound(1113)
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.28) {
                AudioServicesPlaySystemSound(1114)
            }
        }
    }

    func playDecline() {
        playResource("payment_decline") {
            AudioServicesPlaySystemSound(1053) // low reject-ish
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) {
                AudioServicesPlaySystemSound(1073)
            }
        }
    }

    func playCancel() {
        playResource("payment_cancel") {
            AudioServicesPlaySystemSound(1053)
        }
    }

    func playDonate() {
        playResource("payment_success") {
            AudioServicesPlaySystemSound(1113)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.14) {
                AudioServicesPlaySystemSound(1114)
            }
        }
    }

    private func playResource(_ name: String, fallback: @escaping () -> Void) {
        guard let url = Bundle.main.url(forResource: name, withExtension: "wav") else {
            fallback()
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
            fallback()
        }
    }
}
