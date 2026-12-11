import SwiftUI

enum TimepayTheme {
    static let backgroundTop = Color(red: 0.02, green: 0.05, blue: 0.12)
    static let backgroundBottom = Color(red: 0.05, green: 0.10, blue: 0.22)
    static let accentBlue = Color(red: 0.25, green: 0.52, blue: 1.0)
    static let accentBlueSoft = Color(red: 0.40, green: 0.70, blue: 1.0)
    static let glassStroke = Color.white.opacity(0.22)
    static let glassFill = Color.white.opacity(0.08)
    static let success = Color(red: 0.30, green: 0.90, blue: 0.70)
    static let danger = Color(red: 1.0, green: 0.38, blue: 0.42)
    static let textPrimary = Color.white
    static let textSecondary = Color.white.opacity(0.62)

    /// Kept for older call sites; maps to blue accent.
    static let accentViolet = accentBlue

    static var backgroundGradient: LinearGradient {
        LinearGradient(
            colors: [backgroundTop, backgroundBottom, Color(red: 0.08, green: 0.14, blue: 0.28)],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    static var accentGradient: LinearGradient {
        LinearGradient(
            colors: [accentBlue, accentBlueSoft],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }
}

struct LiquidGlassBackground: View {
    var body: some View {
        ZStack {
            TimepayTheme.backgroundGradient
            Circle()
                .fill(TimepayTheme.accentBlue.opacity(0.18))
                .frame(width: 320, height: 320)
                .blur(radius: 80)
                .offset(x: 110, y: -220)
            Circle()
                .fill(TimepayTheme.accentBlueSoft.opacity(0.12))
                .frame(width: 280, height: 280)
                .blur(radius: 70)
                .offset(x: -140, y: 260)
        }
        .ignoresSafeArea()
    }
}

struct GlassCard<Content: View>: View {
    var padding: CGFloat = 18
    @ViewBuilder var content: Content

    var body: some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background {
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .fill(.ultraThinMaterial)
                    .overlay {
                        RoundedRectangle(cornerRadius: 24, style: .continuous)
                            .strokeBorder(
                                LinearGradient(
                                    colors: [Color.white.opacity(0.35), Color.white.opacity(0.08)],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                ),
                                lineWidth: 1
                            )
                    }
                    .shadow(color: TimepayTheme.accentBlue.opacity(0.18), radius: 20, y: 8)
            }
    }
}
