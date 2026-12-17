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

/// Soft Apple-like springs shared across screens.
enum TimepayMotion {
    static let snappy = Animation.spring(response: 0.32, dampingFraction: 0.86)
    static let soft = Animation.spring(response: 0.48, dampingFraction: 0.88)
    static let settle = Animation.spring(response: 0.42, dampingFraction: 0.9)
    static let press = Animation.spring(response: 0.26, dampingFraction: 0.78)
    /// Pay hero / symbol morph — slightly bouncier than soft.
    static let hero = Animation.spring(response: 0.42, dampingFraction: 0.72)
    /// Success bloom / ripple expand.
    static let bloom = Animation.spring(response: 0.55, dampingFraction: 0.78)
    /// Phase cross-fade for titles and secondary copy.
    static let phase = Animation.spring(response: 0.38, dampingFraction: 0.9)
}

struct LiquidGlassBackground: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var drift = false
    /// Tint only — snow lives once on RootView so the app never multiplies TimelineViews.
    var winterEnabled: Bool = false

    var body: some View {
        ZStack {
            if winterEnabled {
                LinearGradient(
                    colors: [
                        Color(red: 0.02, green: 0.06, blue: 0.14),
                        Color(red: 0.06, green: 0.12, blue: 0.24),
                        Color(red: 0.10, green: 0.18, blue: 0.32)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            } else {
                TimepayTheme.backgroundGradient
            }

            Circle()
                .fill(
                    RadialGradient(
                        colors: [
                            (winterEnabled ? Color(red: 0.55, green: 0.82, blue: 1.0) : TimepayTheme.accentBlue)
                                .opacity(winterEnabled ? 0.42 : 0.5),
                            .clear
                        ],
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
                        colors: [TimepayTheme.accentCyan.opacity(winterEnabled ? 0.38 : 0.28), .clear],
                        center: .center,
                        startRadius: 4,
                        endRadius: 170
                    )
                )
                .frame(width: 320, height: 320)
                .offset(x: drift ? -160 : -110, y: drift ? 300 : 230)
                .blur(radius: 8)

            Circle()
                .fill(Color.white.opacity(winterEnabled ? 0.10 : 0))
                .frame(width: 260, height: 260)
                .offset(x: -40, y: drift ? -120 : -80)
                .blur(radius: 40)

            Circle()
                .fill(TimepayTheme.accentBlueSoft.opacity(winterEnabled ? 0.22 : 0.16))
                .frame(width: 240, height: 240)
                .offset(x: 50, y: drift ? 140 : 80)
                .blur(radius: 55)

            Rectangle()
                .fill(.ultraThinMaterial)
                .opacity(winterEnabled ? 0.12 : 0.16)
                .ignoresSafeArea()

            LinearGradient(
                colors: [
                    Color.white.opacity(winterEnabled ? 0.22 : 0.14),
                    .clear,
                    Color.white.opacity(winterEnabled ? 0.10 : 0.06)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .blendMode(.screen)

            if winterEnabled {
                WinterAmbientVeil()
            }
        }
        .ignoresSafeArea()
        .onAppear {
            // Soft ambient drift only — skip when Reduce Motion is on.
            guard !reduceMotion else { return }
            withAnimation(.easeInOut(duration: 14).repeatForever(autoreverses: true)) {
                drift = true
            }
        }
    }
}

private struct WinterAtmosphereKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    var winterAtmosphere: Bool {
        get { self[WinterAtmosphereKey.self] }
        set { self[WinterAtmosphereKey.self] = newValue }
    }
}

struct GlassCard<Content: View>: View {
    var padding: CGFloat = 18
    var corner: CGFloat = 28
    @Environment(\.winterAtmosphere) private var winter
    @ViewBuilder var content: Content

    var body: some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .modifier(LiquidGlassPanel(corner: corner))
            // Soft wash only — never a frost stroke (looked like a stuck border).
            .winterFrost(enabled: winter, corner: corner)
    }
}

/// iOS 26 Liquid Glass when available; material stack otherwise.
struct LiquidGlassPanel: ViewModifier {
    var corner: CGFloat
    var interactive: Bool = false

    func body(content: Content) -> some View {
        if #available(iOS 26.0, *) {
            content
                .glassEffect(
                    interactive
                        ? .regular.tint(TimepayTheme.accentBlue.opacity(0.35)).interactive()
                        : .regular.tint(TimepayTheme.accentBlue.opacity(0.22)),
                    in: .rect(cornerRadius: corner)
                )
                .shadow(color: Color.black.opacity(0.22), radius: 18, y: 10)
        } else {
            content
                .background {
                    ZStack {
                        RoundedRectangle(cornerRadius: corner, style: .continuous)
                            .fill(.ultraThinMaterial)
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
                        RoundedRectangle(cornerRadius: corner, style: .continuous)
                            .strokeBorder(TimepayTheme.glassStrokeGradient, lineWidth: 1.1)
                        RoundedRectangle(cornerRadius: corner, style: .continuous)
                            .fill(
                                LinearGradient(
                                    colors: [Color.white.opacity(0.16), .clear],
                                    startPoint: .top,
                                    endPoint: .center
                                )
                            )
                            .blendMode(.plusLighter)
                            .opacity(0.5)
                    }
                    .shadow(color: Color.black.opacity(0.32), radius: 20, y: 12)
                    .shadow(color: TimepayTheme.accentBlue.opacity(0.18), radius: 22, y: 8)
                }
        }
    }
}

struct GlassPrimaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.94 : 1)
            .opacity(configuration.isPressed ? 0.88 : 1)
            .animation(TimepayMotion.press, value: configuration.isPressed)
    }
}

/// Shared SF Symbol morph helper for Apple-like icon transitions.
struct MorphingSymbol: View {
    let systemName: String
    var size: CGFloat = 22
    var weight: Font.Weight = .semibold
    var tint: Color = .white
    var bounce: Bool = true

    var body: some View {
        Image(systemName: systemName)
            .font(.system(size: size, weight: weight))
            .foregroundStyle(tint)
            .symbolRenderingMode(.hierarchical)
            .contentTransition(.symbolEffect(.replace))
            .symbolEffect(.bounce, value: bounce ? systemName : "")
    }
}
