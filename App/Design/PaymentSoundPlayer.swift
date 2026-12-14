import AVFoundation
import AudioToolbox
import Foundation

@MainActor
final class PaymentSoundPlayer {
    static let shared = PaymentSoundPlayer()

    private var player: AVAudioPlayer?
    /// Cancels stacked cash/soft follow-up callbacks when a new sound starts.
    private var playGeneration = 0

    private enum Key {
        static let payId = "timepay.sound.payId"
        static let declineId = "timepay.sound.declineId"
        static let volume = "timepay.sound.volume"
        static let enabled = "timepay.sound.enabled"
    }

    static func syncFromSettings(_ s: AppSettings) {
        let defaults = UserDefaults.standard
        defaults.set(normalizedPay(s.paySoundId), forKey: Key.payId)
        defaults.set(normalizedDecline(s.declineSoundId), forKey: Key.declineId)
        defaults.set(min(1, max(0, s.soundVolume)), forKey: Key.volume)
        defaults.set(s.soundEnabled, forKey: Key.enabled)
    }

    func playSuccess() {
        guard canPlay else { return }
        player?.stop()
        playGeneration += 1
        let gen = playGeneration
        switch paySoundId {
        case "ping":
            playResource("ping") {
                self.playBundled("payment_success", volumeScale: 0.95, rate: 1.25) {
                    self.system(1109)
                }
            }
        case "soft":
            playBundled("payment_success", volumeScale: 0.45, rate: 0.82) {
                self.system(1109)
                self.after(0.16, generation: gen) { self.system(1113) }
            }
        case "cash":
            playBundled("payment_success", volumeScale: 1.0, rate: 1.05) {
                self.system(1109)
                self.after(0.1, generation: gen) { self.system(1114) }
            }
            after(0.18, generation: gen) {
                self.playBundled("payment_success", volumeScale: 0.7, rate: 1.35) {
                    self.system(1114)
                }
            }
        default:
            playResource("payment_success") {
                self.system(1109)
                self.after(0.11, generation: gen) { self.system(1113) }
                self.after(0.28, generation: gen) { self.system(1114) }
            }
        }
    }

    func playDecline() {
        guard canPlay else { return }
        player?.stop()
        playGeneration += 1
        let gen = playGeneration
        switch declineSoundId {
        case "mute":
            return
        case "thud":
            playResource("thud") { self.system(1053) }
        case "buzz":
            playResource("buzz") {
                self.system(1073)
                self.after(0.12, generation: gen) { self.system(1053) }
            }
        default:
            playResource("payment_decline") {
                self.system(1053)
                self.after(0.12, generation: gen) { self.system(1073) }
            }
        }
    }

    func playCancel() {
        guard canPlay else { return }
        player?.stop()
        playGeneration += 1
        playResource("payment_cancel") { self.system(1053) }
    }

    func playDonate() {
        playSuccess()
    }

    private var canPlay: Bool {
        soundsEnabled && soundVolume > 0.001
    }

    private var soundsEnabled: Bool {
        let defaults = UserDefaults.standard
        guard defaults.object(forKey: Key.enabled) != nil else { return true }
        return defaults.bool(forKey: Key.enabled)
    }

    private var soundVolume: Float {
        let defaults = UserDefaults.standard
        guard defaults.object(forKey: Key.volume) != nil else { return 0.85 }
        return Float(min(1, max(0, defaults.double(forKey: Key.volume))))
    }

    private var paySoundId: String {
        Self.normalizedPay(UserDefaults.standard.string(forKey: Key.payId) ?? "chime")
    }

    private var declineSoundId: String {
        Self.normalizedDecline(UserDefaults.standard.string(forKey: Key.declineId) ?? "reject")
    }

    private static func normalizedPay(_ id: String) -> String {
        switch id {
        case "chime", "ping", "soft", "cash": return id
        default: return "chime"
        }
    }

    private static func normalizedDecline(_ id: String) -> String {
        switch id {
        case "reject", "thud", "buzz", "mute": return id
        default: return "reject"
        }
    }

    private func system(_ id: SystemSoundID) {
        guard canPlay else { return }
        AudioServicesPlaySystemSound(id)
    }

    private func after(_ delay: Double, generation: Int? = nil, _ work: @escaping () -> Void) {
        let gen = generation
        DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
            if let gen, gen != self.playGeneration { return }
            work()
        }
    }

    private func playResource(_ name: String, fallback: @escaping () -> Void) {
        playBundled(name, volumeScale: 1, rate: 1, fallback: fallback)
    }

    private func playBundled(
        _ name: String,
        volumeScale: Float,
        rate: Float,
        fallback: @escaping () -> Void
    ) {
        guard let url = Bundle.main.url(forResource: name, withExtension: "wav") else {
            fallback()
            return
        }
        do {
            try AVAudioSession.sharedInstance().setCategory(.playback, mode: .default, options: [.mixWithOthers])
            try AVAudioSession.sharedInstance().setActive(true)
            player?.stop()
            let p = try AVAudioPlayer(contentsOf: url)
            p.enableRate = true
            p.rate = min(2.0, max(0.5, rate))
            p.volume = min(1, max(0, soundVolume * volumeScale))
            p.prepareToPlay()
            player = p
            p.play()
        } catch {
            fallback()
        }
    }
}
