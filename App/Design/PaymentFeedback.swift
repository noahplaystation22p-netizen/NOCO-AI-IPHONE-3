import Foundation

/// One place for success / failure feedback — avoids stacked toasts + mismatched haptics.
@MainActor
enum PaymentFeedback {
    static func success(_ message: String? = nil, playSound: Bool = true) {
        PaymentHaptics.success()
        if playSound {
            PaymentSoundPlayer.shared.playSuccess()
        }
        if let message, !message.isEmpty {
            NotificationCenter.default.post(
                name: .timepayFeedbackToast,
                object: nil,
                userInfo: ["text": message, "ok": true]
            )
        }
    }

    static func failure(_ message: String, playSound: Bool = true) {
        PaymentHaptics.error()
        if playSound {
            PaymentSoundPlayer.shared.playDecline()
        }
        NotificationCenter.default.post(
            name: .timepayFeedbackToast,
            object: nil,
            userInfo: ["text": message, "ok": false]
        )
    }

    static func softSuccess(_ message: String) {
        PaymentHaptics.success()
        NotificationCenter.default.post(
            name: .timepayFeedbackToast,
            object: nil,
            userInfo: ["text": message, "ok": true]
        )
    }
}
