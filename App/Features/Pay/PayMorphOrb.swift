import SwiftUI

/// Apple-Pay-style hero: one orb whose SF Symbol morphs phase→phase with gradient rings.
struct PayMorphOrb: View {
    enum Kind: Equatable {
        case preparing
        case ready
        case cooling
        case coolingReady
        case faceID
        case success
        case cancelled
        case failed

        var symbol: String {
            switch self {
            case .preparing: return "creditcard.fill"
            case .ready: return "wave.3.right"
            case .cooling: return "hourglass"
            case .coolingReady: return "hand.tap.fill"
            case .faceID: return "faceid"
            case .success: return "checkmark"
            case .cancelled: return "xmark"
            case .failed: return "exclamationmark.triangle.fill"
            }
        }

        var tint: Color {
            switch self {
            case .success: return TimepayTheme.success
            case .cancelled, .failed: return TimepayTheme.danger
            case .cooling: return TimepayTheme.accentBlueSoft
            case .coolingReady: return TimepayTheme.accentCyan
            case .faceID: return Color.white
            default: return Color.white
            }
        }

        var glow: Color {
            switch self {
            case .success: return TimepayTheme.success
            case .cancelled, .failed: return TimepayTheme.danger
            case .cooling, .coolingReady: return TimepayTheme.accentCyan
            case .faceID: return TimepayTheme.accentBlueSoft
            default: return TimepayTheme.accentBlue
            }
        }
    }

    let kind: Kind
    var reduceMotion: Bool = false

    @State private var spin = false
    @State private var breathe = false
    @State private var burst = false
    @State private var sparkle = false
    @State private var appearScale: CGFloat = 0.86

    var body: some View {
        ZStack {
            ambient

            if kind == .success {
                successRipples
                sparkles
            }

            // Soft rotating gradient halo
            Circle()
                .strokeBorder(
                    AngularGradient(
                        colors: haloColors,
                        center: .center
                    ),
                    lineWidth: kind == .success ? 3.2 : 2.2
                )
                .frame(width: 168, height: 168)
                .rotationEffect(.degrees(spin ? 360 : 0))
                .opacity(kind == .cancelled ? 0.35 : 0.85)
                .scaleEffect(breathe ? 1.045 : 0.965)
                .blur(radius: kind == .success ? 0.2 : 0)

            // Glass core
            Circle()
                .fill(.ultraThinMaterial)
                .frame(width: 136, height: 136)
                .overlay {
                    Circle()
                        .fill(
                            RadialGradient(
                                colors: [
                                    kind.glow.opacity(kind == .success ? 0.28 : 0.14),
                                    Color.clear
                                ],
                                center: .center,
                                startRadius: 8,
                                endRadius: 70
                            )
                        )
                }
                .overlay {
                    Circle()
                        .strokeBorder(
                            LinearGradient(
                                colors: [
                                    Color.white.opacity(0.55),
                                    kind.glow.opacity(0.55),
                                    Color.white.opacity(0.12)
                                ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            lineWidth: 1.5
                        )
                }
                .shadow(color: kind.glow.opacity(0.55), radius: kind == .success || kind == .cancelled ? 30 : 18)
                .scaleEffect(burst && kind == .success ? 1.06 : 1.0)

            // Single morphing symbol — Apple's replace transition
            Image(systemName: kind.symbol)
                .font(.system(size: symbolSize, weight: kind == .success || kind == .cancelled ? .bold : .medium))
                .foregroundStyle(symbolStyle)
                .symbolRenderingMode(.hierarchical)
                .contentTransition(.symbolEffect(.replace))
                .symbolEffect(.pulse, options: .repeating, isActive: !reduceMotion && (kind == .ready || kind == .faceID || kind == .preparing))
                .symbolEffect(.bounce, value: kind)
                .scaleEffect(appearScale)
        }
        .frame(height: 230)
        .onAppear { bootMotion() }
        .onChange(of: kind) { _, new in
            react(to: new)
        }
    }

    private var symbolSize: CGFloat {
        switch kind {
        case .success, .cancelled: return 52
        case .faceID: return 48
        default: return 44
        }
    }

    private var symbolStyle: AnyShapeStyle {
        switch kind {
        case .success:
            return AnyShapeStyle(
                LinearGradient(
                    colors: [TimepayTheme.success, TimepayTheme.accentCyan],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            )
        case .cancelled, .failed:
            return AnyShapeStyle(
                LinearGradient(
                    colors: [TimepayTheme.danger, Color.orange.opacity(0.85)],
                    startPoint: .top,
                    endPoint: .bottom
                )
            )
        case .faceID:
            return AnyShapeStyle(
                LinearGradient(
                    colors: [.white, TimepayTheme.accentBlueSoft],
                    startPoint: .top,
                    endPoint: .bottom
                )
            )
        default:
            return AnyShapeStyle(
                LinearGradient(
                    colors: [.white, TimepayTheme.accentCyan.opacity(0.9)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            )
        }
    }

    private var haloColors: [Color] {
        switch kind {
        case .success:
            return [TimepayTheme.success, TimepayTheme.accentCyan, TimepayTheme.success.opacity(0.4), TimepayTheme.success]
        case .cancelled, .failed:
            return [TimepayTheme.danger, Color.orange.opacity(0.7), TimepayTheme.danger.opacity(0.35), TimepayTheme.danger]
        case .faceID:
            return [TimepayTheme.accentBlue, TimepayTheme.accentCyan, .white.opacity(0.5), TimepayTheme.accentBlue]
        case .cooling, .coolingReady:
            return [TimepayTheme.accentCyan, TimepayTheme.accentBlueSoft, TimepayTheme.accentBlue, TimepayTheme.accentCyan]
        default:
            return [TimepayTheme.accentBlue, TimepayTheme.accentCyan, Color.white.opacity(0.45), TimepayTheme.accentBlue]
        }
    }

    private var ambient: some View {
        Circle()
            .fill(
                RadialGradient(
                    colors: [kind.glow.opacity(0.42), kind.glow.opacity(0.08), .clear],
                    center: .center,
                    startRadius: 20,
                    endRadius: 160
                )
            )
            .frame(width: 320, height: 320)
            .scaleEffect(breathe ? 1.12 : 0.92)
            .blur(radius: 8)
            .allowsHitTesting(false)
    }

    private var successRipples: some View {
        ForEach(0..<3, id: \.self) { i in
            Circle()
                .strokeBorder(
                    LinearGradient(
                        colors: [TimepayTheme.success.opacity(0.55), TimepayTheme.accentCyan.opacity(0.15)],
                        startPoint: .top,
                        endPoint: .bottom
                    ),
                    lineWidth: 2
                )
                .frame(width: 150, height: 150)
                .scaleEffect(burst ? 1.35 + CGFloat(i) * 0.28 : 0.55)
                .opacity(burst ? 0 : 0.7)
        }
    }

    private var sparkles: some View {
        ForEach(0..<10, id: \.self) { i in
            Circle()
                .fill(
                    LinearGradient(
                        colors: [TimepayTheme.success, TimepayTheme.accentCyan],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .frame(width: sparkle ? 4 : 7, height: sparkle ? 4 : 7)
                .offset(y: sparkle ? -125 : -48)
                .rotationEffect(.degrees(Double(i) * 36))
                .opacity(sparkle ? 0 : 1)
                .blur(radius: sparkle ? 1.5 : 0)
        }
    }

    private func bootMotion() {
        appearScale = reduceMotion ? 1 : 0.86
        withAnimation(reduceMotion ? nil : TimepayMotion.hero) {
            appearScale = 1
        }
        guard !reduceMotion else {
            breathe = true
            return
        }
        withAnimation(.easeInOut(duration: 2.4).repeatForever(autoreverses: true)) {
            breathe = true
        }
        withAnimation(.linear(duration: 8).repeatForever(autoreverses: false)) {
            spin = true
        }
    }

    private func react(to new: Kind) {
        guard !reduceMotion else {
            if new == .success { burst = true; sparkle = true }
            return
        }
        withAnimation(TimepayMotion.hero) {
            appearScale = 1.08
        }
        withAnimation(TimepayMotion.settle) {
            appearScale = 1.0
        }
        if new == .success {
            burst = false
            sparkle = false
            withAnimation(TimepayMotion.bloom) {
                burst = true
            }
            withAnimation(.easeOut(duration: 0.85).delay(0.05)) {
                sparkle = true
            }
        } else {
            burst = false
            sparkle = false
        }
    }
}
