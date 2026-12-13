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

/// Single full-screen falling snow. Use **one** instance app-wide — never per card / sheet.
struct WinterSnowOverlay: View {
    var intensity: Int = 52
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ObservedObject private var snowGate = WinterSnowController.shared
    @State private var flakes: [Snowflake] = []

    private var isPaused: Bool { reduceMotion || snowGate.paused }

    var body: some View {
        TimelineView(.animation(minimumInterval: reduceMotion ? 1.0 : 1.0 / 20.0, paused: isPaused)) { timeline in
            Canvas { context, size in
                guard size.width > 1, size.height > 1 else { return }
                let t = timeline.date.timeIntervalSinceReferenceDate
                let travel = size.height + 80
                for flake in flakes {
                    if reduceMotion || snowGate.paused {
                        let x = flake.x * size.width
                        let y = flake.y * size.height
                        drawFlake(context: &context, at: CGPoint(x: x, y: y), flake: flake, spin: flake.phase)
                        continue
                    }
                    let fall = CGFloat(t * flake.speed) + flake.y * travel
                    let y = fall.truncatingRemainder(dividingBy: travel) - 40
                    let x = flake.x * size.width
                        + sin(t * flake.wobble + flake.phase) * flake.drift
                        + cos(t * flake.wobble * 0.55 + flake.phase) * (flake.drift * 0.35)
                    let spin = t * flake.spin + flake.phase
                    drawFlake(context: &context, at: CGPoint(x: x, y: y), flake: flake, spin: spin)
                }
            }
        }
        .allowsHitTesting(false)
        .onAppear {
            let count = min(intensity, 28)
            if flakes.count != count {
                flakes = (0..<count).map { Snowflake.random(seed: $0) }
            }
        }
        .onChange(of: intensity) { _, new in
            let count = min(new, 28)
            flakes = (0..<count).map { Snowflake.random(seed: $0) }
        }
    }

    private func drawFlake(context: inout GraphicsContext, at point: CGPoint, flake: Snowflake, spin: Double) {
        var ctx = context
        ctx.opacity = flake.opacity
        ctx.translateBy(x: point.x, y: point.y)
        ctx.rotate(by: .radians(spin))

        let s = flake.size
        ctx.fill(
            Path(ellipseIn: CGRect(x: -s * 0.5, y: -s * 0.5, width: s, height: s)),
            with: .color(.white.opacity(0.4))
        )
        let arm = Path { p in
            p.addRect(CGRect(x: -s * 0.11, y: -s * 0.55, width: s * 0.22, height: s * 1.1))
            p.addRect(CGRect(x: -s * 0.55, y: -s * 0.11, width: s * 1.1, height: s * 0.22))
        }
        ctx.fill(arm, with: .color(.white))
        ctx.rotate(by: .degrees(45))
        let diag = Path { p in
            p.addRect(CGRect(x: -s * 0.09, y: -s * 0.42, width: s * 0.18, height: s * 0.84))
            p.addRect(CGRect(x: -s * 0.42, y: -s * 0.09, width: s * 0.84, height: s * 0.18))
        }
        ctx.opacity = flake.opacity * 0.8
        ctx.fill(diag, with: .color(.white))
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
    var spin: Double

    static func random(seed: Int) -> Snowflake {
        // Deterministic-ish spread so reloads don't "jump" all flakes.
        var rng = SeededRNG(seed: UInt64(seed &+ 17) &* 1_099_511_628_211)
        return Snowflake(
            x: CGFloat(rng.nextUnit()),
            y: CGFloat(rng.nextUnit()),
            size: CGFloat(rng.next(in: 2.2...7.5)),
            speed: CGFloat(rng.next(in: 22...62)),
            wobble: rng.next(in: 0.45...1.6),
            drift: CGFloat(rng.next(in: 8...22)),
            phase: rng.next(in: 0...(2 * .pi)),
            opacity: rng.next(in: 0.35...0.92),
            spin: rng.next(in: 0.4...1.8)
        )
    }
}

private struct SeededRNG {
    private var state: UInt64
    init(seed: UInt64) { state = seed == 0 ? 0x9E3779B97F4A7C15 : seed }
    mutating func nextUInt64() -> UInt64 {
        state &+= 0x9E3779B97F4A7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
        z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
        return z ^ (z >> 31)
    }
    mutating func nextUnit() -> Double {
        Double(nextUInt64() % 10_000) / 10_000.0
    }
    mutating func next(in range: ClosedRange<Double>) -> Double {
        range.lowerBound + nextUnit() * (range.upperBound - range.lowerBound)
    }
}

/// Soft icy wash for glass panels — **no stroke/border** (borders don't rotate with cards).
struct WinterFrostModifier: ViewModifier {
    var enabled: Bool
    var corner: CGFloat

    func body(content: Content) -> some View {
        content.overlay {
            if enabled {
                RoundedRectangle(cornerRadius: corner, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [
                                Color.white.opacity(0.10),
                                Color.clear,
                                Color.cyan.opacity(0.05)
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .blendMode(.screen)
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

/// Cool winter sky wash behind content when Winter Edition is on.
struct WinterAmbientVeil: View {
    var body: some View {
        ZStack {
            LinearGradient(
                colors: [
                    Color(red: 0.55, green: 0.78, blue: 1.0).opacity(0.14),
                    Color.clear,
                    Color(red: 0.7, green: 0.88, blue: 1.0).opacity(0.08)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            RadialGradient(
                colors: [Color.white.opacity(0.12), .clear],
                center: .topTrailing,
                startRadius: 10,
                endRadius: 280
            )
            .blendMode(.screen)
        }
        .allowsHitTesting(false)
        .ignoresSafeArea()
    }
}
