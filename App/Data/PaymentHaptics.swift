import UIKit

enum PaymentHaptics {
    private static let profileKey = "timepay.haptic.profile"

    private enum Profile: String {
        case off
        case minimal
        case premium
    }

    static func syncFromSettings(_ s: AppSettings) {
        let raw = s.hapticProfile
        let profile = Profile(rawValue: raw)?.rawValue ?? Profile.premium.rawValue
        UserDefaults.standard.set(profile, forKey: profileKey)
    }

    private static var profile: Profile {
        let raw = UserDefaults.standard.string(forKey: profileKey) ?? Profile.premium.rawValue
        return Profile(rawValue: raw) ?? .premium
    }

    @MainActor
    static func soft() {
        guard profile == .premium else { return }
        UIImpactFeedbackGenerator(style: .soft).impactOccurred(intensity: 0.7)
    }

    @MainActor
    static func light() {
        switch profile {
        case .off: return
        case .minimal:
            UIImpactFeedbackGenerator(style: .light).impactOccurred(intensity: 0.55)
        case .premium:
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
        }
    }

    @MainActor
    static func medium() {
        switch profile {
        case .off: return
        case .minimal:
            UIImpactFeedbackGenerator(style: .medium).impactOccurred(intensity: 0.6)
        case .premium:
            UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        }
    }

    @MainActor
    static func rigid() {
        guard profile != .off else { return }
        let intensity: CGFloat = profile == .minimal ? 0.7 : 0.9
        UIImpactFeedbackGenerator(style: .rigid).impactOccurred(intensity: intensity)
    }

    @MainActor
    static func success() {
        switch profile {
        case .off:
            return
        case .minimal:
            UINotificationFeedbackGenerator().notificationOccurred(.success)
        case .premium:
            UINotificationFeedbackGenerator().notificationOccurred(.success)
            UIImpactFeedbackGenerator(style: .heavy).impactOccurred(intensity: 0.85)
        }
    }

    @MainActor
    static func warning() {
        guard profile != .off else { return }
        UINotificationFeedbackGenerator().notificationOccurred(.warning)
    }

    @MainActor
    static func error() {
        guard profile != .off else { return }
        UINotificationFeedbackGenerator().notificationOccurred(.error)
    }

    @MainActor
    static func holdStart() {
        guard profile == .premium else { return }
        UIImpactFeedbackGenerator(style: .rigid).impactOccurred(intensity: 0.85)
    }

    @MainActor
    static func stepChange() {
        guard profile == .premium else { return }
        UIImpactFeedbackGenerator(style: .medium).impactOccurred(intensity: 1.0)
    }

    /// Soft tick when the pay orb morphs between phases.
    @MainActor
    static func morph() {
        guard profile == .premium else { return }
        UIImpactFeedbackGenerator(style: .soft).impactOccurred(intensity: 0.55)
        UISelectionFeedbackGenerator().selectionChanged()
    }

    /// Apple-Pay-like success cascade: medium → success → soft tail.
    /// Minimal keeps a single success tap; the cascade itself is premium-only.
    @MainActor
    static func successCascade() {
        switch profile {
        case .off:
            return
        case .minimal:
            UINotificationFeedbackGenerator().notificationOccurred(.success)
        case .premium:
            let medium = UIImpactFeedbackGenerator(style: .medium)
            let heavy = UIImpactFeedbackGenerator(style: .heavy)
            let soft = UIImpactFeedbackGenerator(style: .soft)
            let note = UINotificationFeedbackGenerator()
            medium.prepare()
            heavy.prepare()
            soft.prepare()
            note.prepare()
            medium.impactOccurred(intensity: 0.9)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) {
                note.notificationOccurred(.success)
                heavy.impactOccurred(intensity: 0.75)
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.22) {
                soft.impactOccurred(intensity: 0.65)
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.38) {
                soft.impactOccurred(intensity: 0.4)
            }
        }
    }

    /// Double-up confirm — crisp rigid then light. Minimal is one light tap.
    @MainActor
    static func confirmTap() {
        switch profile {
        case .off:
            return
        case .minimal:
            UIImpactFeedbackGenerator(style: .light).impactOccurred(intensity: 0.55)
        case .premium:
            UIImpactFeedbackGenerator(style: .rigid).impactOccurred(intensity: 1.0)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.06) {
                UIImpactFeedbackGenerator(style: .light).impactOccurred(intensity: 0.7)
            }
        }
    }
}
