import AVFoundation
import Foundation
import MediaPlayer
import UIKit

/// Saves / restores hardware volume around pay → social app using public MPVolumeView.
@MainActor
enum PayVolumeCoordinator {
    private static let savedKey = "timepay.volume.savedBeforePay"
    private static let pendingRestoreKey = "timepay.volume.pendingRestore"
    /// Quiet level after a successful pay (TikTok / Instagram / YouTube / stay).
    private static let quietAfterPay: Float = 0.10

    static var currentOutput: Float {
        AVAudioSession.sharedInstance().outputVolume
    }

    /// Capture user volume once when entering volume-confirm (before parking at mid).
    static func captureBeforePay() {
        let v = currentOutput
        UserDefaults.standard.set(Double(v), forKey: savedKey)
        UserDefaults.standard.set(false, forKey: pendingRestoreKey)
    }

    /// After successful pay — always drop hardware volume to 10 %.
    static func applyQuietForSocialApp() {
        SystemVolume.set(quietAfterPay)
        UserDefaults.standard.set(false, forKey: pendingRestoreKey)
    }

    /// Cancel / abort pay — restore the volume captured before parking at mid.
    static func restoreIfNeeded(force: Bool = false) {
        let pending = UserDefaults.standard.bool(forKey: pendingRestoreKey)
        guard force || pending else { return }
        let saved = Float(UserDefaults.standard.double(forKey: savedKey))
        let target = saved > 0.01 ? min(0.95, max(0.05, saved)) : 0.5
        SystemVolume.set(target)
        UserDefaults.standard.set(false, forKey: pendingRestoreKey)
    }
}
