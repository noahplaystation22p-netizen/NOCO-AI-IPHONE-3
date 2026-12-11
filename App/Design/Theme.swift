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

            // Large liquid blobs
            Circle()
                .fill(
                    RadialGradient(
                        colors: [TimepayTheme.accentBlue.opacity(0.45), .clear],
                        center: .center,
                        startRadius: 10,
                        endRadius: 180
                    )
                )
                .frame(width: 360, height: 360)
                .offset(x: drift ? 130 : 100, y: drift ? -240 : -200)
                .blur(radius: 8)

            Circle()
                .fill(
                    RadialGradient(
                        colors: [TimepayTheme.accentCyan.opacity(0.22), .clear],
                        center: .center,
                        startRadius: 4,
                        endRadius: 160
                    )
                )
                .frame(width: 300, height: 300)
                .offset(x: drift ? -150 : -120, y: drift ? 280 : 240)
                .blur(radius: 10)

            Circle()
                .fill(TimepayTheme.accentBlueSoft.opacity(0.12))
                .frame(width: 220, height: 220)
                .offset(x: 40, y: drift ? 120 : 90)
                .blur(radius: 50)

            // Specular sheet
            LinearGradient(
                colors: [Color.white.opacity(0.08), .clear, Color.white.opacity(0.03)],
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

                    // Inner highlight rim
                    RoundedRectangle(cornerRadius: corner, style: .continuous)
                        .strokeBorder(TimepayTheme.glassStrokeGradient, lineWidth: 1.2)

                    // Top shine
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
