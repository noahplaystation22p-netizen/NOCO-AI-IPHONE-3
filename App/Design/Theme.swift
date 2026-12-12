import SwiftUI

enum TimepayTheme {
    static let backgroundTop = Color(red: 0.01, green: 0.03, blue: 0.09)
    static let backgroundMid = Color(red: 0.04, green: 0.08, blue: 0.18)
    static let backgroundBottom = Color(red: 0.07, green: 0.12, blue: 0.28)
    static let accentBlue = Color(red: 0.22, green: 0.50, blue: 1.0)
    static let accentBlueSoft = Color(red: 0.45, green: 0.78, blue: 1.0)
    static let accentCyan = Color(red: 0.35, green: 0.92, blue: 1.0)
    static let success = Color(red: 0.30, green: 0.92, blue: 0.72)
    static let danger = Color(red: 1.0, green: 0.38, blue: 0.42)
    static let textPrimary = Color.white
    static let textSecondary = Color.white.opacity(0.64)
    static let accentViolet = accentBlue

    static var backgroundGradient: LinearGradient {
        LinearGradient(
            colors: [backgroundTop, backgroundMid, backgroundBottom],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    static var accentGradient: LinearGradient {
        LinearGradient(
            colors: [accentBlue, accentBlueSoft, accentCyan.opacity(0.9)],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    static var glassStrokeGradient: LinearGradient {
        LinearGradient(
            colors: [
                Color.white.opacity(0.55),
                Color.white.opacity(0.12),
                accentBlue.opacity(0.45)
            ],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }
}

struct LiquidGlassBackground: View {
    @State private var drift = false

    var body: some View {
        ZStack {
            TimepayTheme.backgroundGradient

            Circle()
                .fill(
                    RadialGradient(
                        colors: [TimepayTheme.accentBlue.opacity(0.5), .clear],
                        center: .center,
                        startRadius: 10,
                        endRadius: 200
                    )
                )
                .frame(width: 380, height: 380)
                .offset(x: drift ? 140 : 90, y: drift ? -250 : -190)
                .blur(radius: 6)

            Circle()
                .fill(
                    RadialGradient(
                        colors: [TimepayTheme.accentCyan.opacity(0.28), .clear],
                        center: .center,
                        startRadius: 4,
                        endRadius: 170
                    )
                )
                .frame(width: 320, height: 320)
                .offset(x: drift ? -160 : -110, y: drift ? 300 : 230)
                .blur(radius: 8)

            Circle()
                .fill(TimepayTheme.accentBlueSoft.opacity(0.16))
                .frame(width: 240, height: 240)
                .offset(x: 50, y: drift ? 140 : 80)
                .blur(radius: 55)

            // Frosted glass veil — keeps content readable, lets system tab glass show through edges
            Rectangle()
                .fill(.ultraThinMaterial)
                .opacity(0.28)
                .ignoresSafeArea()

            LinearGradient(
                colors: [Color.white.opacity(0.14), .clear, Color.white.opacity(0.06)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .blendMode(.screen)
        }
        .ignoresSafeArea()
        .onAppear {
            withAnimation(.easeInOut(duration: 7).repeatForever(autoreverses: true)) {
                drift = true
            }
        }
    }
}

struct GlassCard<Content: View>: View {
    var padding: CGFloat = 18
    var corner: CGFloat = 28
    @ViewBuilder var content: Content

    var body: some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background {
                ZStack {
                    RoundedRectangle(cornerRadius: corner, style: .continuous)
                        .fill(.ultraThinMaterial)
                        .background {
                            RoundedRectangle(cornerRadius: corner, style: .continuous)
                                .fill(
                                    LinearGradient(
                                        colors: [
                                            Color.white.opacity(0.14),
                                            Color.white.opacity(0.03),
                                            TimepayTheme.accentBlue.opacity(0.08)
                                        ],
                                        startPoint: .topLeading,
                                        endPoint: .bottomTrailing
                                    )
                                )
                                .blur(radius: 0.5)
                        }

                    RoundedRectangle(cornerRadius: corner, style: .continuous)
                        .strokeBorder(TimepayTheme.glassStrokeGradient, lineWidth: 1.2)

                    RoundedRectangle(cornerRadius: corner, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [Color.white.opacity(0.18), .clear],
                                startPoint: .top,
                                endPoint: .center
                            )
                        )
                        .blendMode(.plusLighter)
                        .opacity(0.55)
                }
                .shadow(color: Color.black.opacity(0.35), radius: 24, y: 14)
                .shadow(color: TimepayTheme.accentBlue.opacity(0.22), radius: 28, y: 10)
            }
    }
}

struct GlassPrimaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .opacity(configuration.isPressed ? 0.92 : 1)
            .animation(.spring(response: 0.28, dampingFraction: 0.8), value: configuration.isPressed)
    }
}
