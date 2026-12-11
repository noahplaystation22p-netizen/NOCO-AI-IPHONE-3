import SwiftUI

enum TimepayTheme {
    static let backgroundTop = Color(red: 0.04, green: 0.05, blue: 0.10)
    static let backgroundBottom = Color(red: 0.08, green: 0.07, blue: 0.16)
    static let accentViolet = Color(red: 0.55, green: 0.40, blue: 0.98)
    static let accentBlue = Color(red: 0.35, green: 0.55, blue: 1.0)
    static let success = Color(red: 0.35, green: 0.85, blue: 0.65)
    static let danger = Color(red: 1.0, green: 0.40, blue: 0.45)
    static let textPrimary = Color.white
    static let textSecondary = Color.white.opacity(0.65)

    static var backgroundGradient: LinearGradient {
        LinearGradient(
            colors: [backgroundTop, backgroundBottom],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    static var accentGradient: LinearGradient {
        LinearGradient(
            colors: [accentViolet, accentBlue],
            startPoint: .leading,
            endPoint: .trailing
        )
    }
}
