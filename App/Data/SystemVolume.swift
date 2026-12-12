import MediaPlayer
import UIKit

enum SystemVolume {
    /// Sets hardware output volume (0…1). Parks mid-range so volume taps keep firing.
    @MainActor
    static func set(_ value: Float) {
        let clamped = max(0.05, min(0.95, value))
        guard let window = UIApplication.shared.connectedScenes
            .compactMap({ $0 as? UIWindowScene })
            .flatMap(\.windows)
            .first(where: \.isKeyWindow)
        else { return }

        let volumeView = MPVolumeView(frame: CGRect(x: -1000, y: -1000, width: 1, height: 1))
        volumeView.alpha = 0.01
        volumeView.isUserInteractionEnabled = false
        window.addSubview(volumeView)

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
            if let slider = volumeView.subviews.first(where: { $0 is UISlider }) as? UISlider {
                slider.value = clamped
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
                volumeView.removeFromSuperview()
            }
        }
    }

    @MainActor
    static func center() {
        set(0.5)
    }
}
