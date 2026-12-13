import UIKit

enum PaymentHaptics {
    @MainActor
    static func soft() {
        UIImpactFeedbackGenerator(style: .soft).impactOccurred(intensity: 0.7)
    }

    @MainActor
    static func light() {
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }

    @MainActor
    static func medium() {
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
    }

    @MainActor
    static func rigid() {
        UIImpactFeedbackGenerator(style: .rigid).impactOccurred(intensity: 0.9)
    }

    @MainActor
    static func success() {
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        UIImpactFeedbackGenerator(style: .heavy).impactOccurred(intensity: 0.85)
    }

    @MainActor
    static func warning() {
        UINotificationFeedbackGenerator().notificationOccurred(.warning)
    }

    @MainActor
    static func error() {
        UINotificationFeedbackGenerator().notificationOccurred(.error)
    }

    @MainActor
    static func holdStart() {
        UIImpactFeedbackGenerator(style: .rigid).impactOccurred(intensity: 0.85)
    }

    @MainActor
    static func stepChange() {
        UIImpactFeedbackGenerator(style: .medium).impactOccurred(intensity: 1.0)
    }

    /// Soft tick when the pay orb morphs between phases.
    @MainActor
    static func morph() {
        UIImpactFeedbackGenerator(style: .soft).impactOccurred(intensity: 0.55)
        UISelectionFeedbackGenerator().selectionChanged()
    }

    /// Apple-Pay-like success cascade: medium → success → soft tail.
    @MainActor
    static func successCascade() {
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

    /// Double-up confirm — crisp rigid then light.
    @MainActor
    static func confirmTap() {
        UIImpactFeedbackGenerator(style: .rigid).impactOccurred(intensity: 1.0)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.06) {
            UIImpactFeedbackGenerator(style: .light).impactOccurred(intensity: 0.7)
        }
    }
}
