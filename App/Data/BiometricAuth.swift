import Foundation
import LocalAuthentication

@MainActor
enum BiometricAuth {
    static var biometryLabel: String {
        let context = LAContext()
        var error: NSError?
        guard context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: &error) else {
            return "Gerätecode"
        }
        switch context.biometryType {
        case .faceID: return "Face ID"
        case .touchID: return "Touch ID"
        case .opticID: return "Optic ID"
        default: return "Biometrie"
        }
    }

    /// Authenticates before a TIMEPAY NFC / payment action.
    static func authorizePayment() async -> Bool {
        await authorize(reason: "TIMEPAY Zahlung mit \(biometryLabel) freigeben")
    }

    /// Protects quest rule edits / card purchases.
    static func authorizeSensitive(reason: String) async -> Bool {
        await authorize(reason: reason)
    }

    private static func authorize(reason: String) async -> Bool {
        let context = LAContext()
        context.localizedCancelTitle = "Abbrechen"
        var error: NSError?

        let policy: LAPolicy
        if context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: &error) {
            policy = .deviceOwnerAuthenticationWithBiometrics
        } else if context.canEvaluatePolicy(.deviceOwnerAuthentication, error: &error) {
            policy = .deviceOwnerAuthentication
        } else {
            return false
        }

        do {
            return try await context.evaluatePolicy(policy, localizedReason: reason)
        } catch {
            return false
        }
    }
}
