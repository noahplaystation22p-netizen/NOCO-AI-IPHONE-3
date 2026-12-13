import AVFoundation
import AudioToolbox
import Foundation

@MainActor
final class PaymentSoundPlayer {
    static let shared = PaymentSoundPlayer()

    private var player: AVAudioPlayer?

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
        switch paySoundId {
        case "ping":
            playResource("ping") { self.system(1109) }
        case "soft":
            playResource("soft") { self.system(1113) }
        case "cash":
            playResource("cash") {
                self.system(1001)
                self.after(0.12) { self.system(1114) }
            }
        default:
            // Branded sting when bundled; otherwise the rising system chime.
            playResource("payment_success") {
                self.system(1109)
                self.after(0.11) { self.system(1113) }
                self.after(0.28) { self.system(1114) }
            }
        }
    }

    func playDecline() {
        guard canPlay else { return }
        player?.stop()
        switch declineSoundId {
        case "mute":
            return
        case "thud":
            playResource("thud") { self.system(1053) }
        case "buzz":
            playResource("buzz") {
                self.system(1073)
                self.after(0.12) { self.system(1053) }
            }
        default:
            playResource("payment_decline") {
                self.system(1053)
                self.after(0.12) { self.system(1073) }
            }
        }
    }

    func playCancel() {
        guard canPlay else { return }
        player?.stop()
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

    private func after(_ delay: Double, _ work: @escaping () -> Void) {
        DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: work)
    }

    private func playResource(_ name: String, fallback: @escaping () -> Void) {
        guard let url = Bundle.main.url(forResource: name, withExtension: "wav") else {
            fallback()
            return
        }
        do {
            try AVAudioSession.sharedInstance().setCategory(.playback, mode: .default, options: [.mixWithOthers])
            try AVAudioSession.sharedInstance().setActive(true)
            player?.stop()
            player = try AVAudioPlayer(contentsOf: url)
            player?.volume = soundVolume
            player?.prepareToPlay()
            player?.play()
        } catch {
            fallback()
        }
    }
}
