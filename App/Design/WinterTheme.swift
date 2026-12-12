import SwiftUI
import SwiftData

@MainActor
enum WinterThemeStore {
    static func syncOwnership(from wallet: WalletState?, settings: AppSettings) {
        if wallet?.ownsCard("winter") == true {
            settings.winterThemeOwned = true
        }
    }

    static func isAtmosphereOn(in context: ModelContext) -> Bool {
        let s = PaymentService.shared.settings(in: context)
        WinterThemeStore.syncOwnership(
            from: {
                var d = FetchDescriptor<WalletState>()
                d.fetchLimit = 1
                return try? context.fetch(d).first
            }(),
            settings: s
        )
        return s.winterThemeOwned && s.winterThemeEnabled
    }

    static func setEnabled(_ on: Bool, in context: ModelContext) {
        let s = PaymentService.shared.settings(in: context)
        guard s.winterThemeOwned || PaymentService.shared.fetchWalletOwnsWinter(in: context) else { return }
        s.winterThemeOwned = true
        s.winterThemeEnabled = on
        try? context.save()
    }
}

extension PaymentService {
    func fetchWalletOwnsWinter(in context: ModelContext) -> Bool {
        var d = FetchDescriptor<WalletState>()
        d.fetchLimit = 1
        let wallet = try? context.fetch(d).first
        return wallet?.ownsCard("winter") == true
    }
}

/// Lightweight falling snow — paused when Reduced Motion is on.
struct WinterSnowOverlay: View {
    var intensity: Int = 28
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var flakes: [Snowflake] = []

    var body: some View {
        TimelineView(.animation(minimumInterval: reduceMotion ? 1.0 : 1.0 / 20.0, paused: reduceMotion)) { timeline in
            Canvas { context, size in
                let t = timeline.date.timeIntervalSinceReferenceDate
                for flake in flakes {
                    let y = reduceMotion
                        ? flake.y * size.height
                        : (flake.y * size.height + CGFloat(t * flake.speed).truncatingRemainder(dividingBy: size.height + 40) - 20)
                    let x = flake.x * size.width + sin(t * flake.wobble + flake.phase) * flake.drift
                    let rect = CGRect(x: x, y: y, width: flake.size, height: flake.size)
                    var ctx = context
                    ctx.opacity = flake.opacity
                    ctx.fill(Path(ellipseIn: rect), with: .color(.white))
                }
            }
        }
        .allowsHitTesting(false)
        .onAppear {
            if flakes.isEmpty {
                flakes = (0..<intensity).map { _ in Snowflake.random() }
            }
        }
    }
}

private struct Snowflake {
    var x: CGFloat
    var y: CGFloat
    var size: CGFloat
    var speed: CGFloat
    var wobble: Double
    var drift: CGFloat
    var phase: Double
    var opacity: Double

    static func random() -> Snowflake {
        Snowflake(
            x: .random(in: 0...1),
            y: .random(in: 0...1),
            size: .random(in: 1.5...4.5),
            speed: .random(in: 12...36),
            wobble: .random(in: 0.4...1.2),
            drift: .random(in: 4...14),
            phase: .random(in: 0...(2 * .pi)),
            opacity: .random(in: 0.18...0.55)
        )
    }
}

/// Soft frost rim for glass panels when winter theme is on.
struct WinterFrostModifier: ViewModifier {
    var enabled: Bool
    var corner: CGFloat

    func body(content: Content) -> some View {
        content.overlay {
            if enabled {
                RoundedRectangle(cornerRadius: corner, style: .continuous)
                    .strokeBorder(
                        LinearGradient(
                            colors: [
                                Color.white.opacity(0.45),
                                Color.white.opacity(0.08),
                                Color.cyan.opacity(0.22)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 1.15
                    )
                    .blendMode(.screen)
                    .allowsHitTesting(false)
                // Tiny ice sparkles at corners
                GeometryReader { geo in
                    ForEach(0..<5, id: \.self) { i in
                        Circle()
                            .fill(Color.white.opacity(0.35))
                            .frame(width: 2.5, height: 2.5)
                            .position(
                                x: CGFloat([12, geo.size.width - 14, 18, geo.size.width - 20, geo.size.width * 0.5][i]),
                                y: CGFloat([14, 16, geo.size.height - 12, geo.size.height - 14, 10][i])
                            )
                    }
                }
                .allowsHitTesting(false)
            }
        }
    }
}

extension View {
    func winterFrost(enabled: Bool, corner: CGFloat = 28) -> some View {
        modifier(WinterFrostModifier(enabled: enabled, corner: corner))
    }
}
