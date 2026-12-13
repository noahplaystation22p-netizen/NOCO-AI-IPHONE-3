import SwiftUI

/// Shared mini-demos for onboarding scenes (non-interactive, visual only).
enum OnboardingDemo {

    /// Compact wallet hint — never blocks pay/clock animations in intros.
    struct WalletGlance: View {
        var balance: Int
        @Environment(\.accessibilityReduceMotion) private var reduceMotion
        @State private var shown = 0

        var body: some View {
            VStack(spacing: 12) {
                Image(systemName: "wallet.pass.fill")
                    .font(.system(size: 38, weight: .semibold))
                    .foregroundStyle(
                        LinearGradient(
                            colors: [TimepayTheme.accentCyan, TimepayTheme.accentBlueSoft],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .symbolEffect(.pulse, options: .repeating.speed(0.35), isActive: !reduceMotion)

                Text("\(shown) Min")
                    .font(.system(size: 30, weight: .bold, design: .rounded).monospacedDigit())
                    .foregroundStyle(.white)
                    .contentTransition(.numericText())
            }
            .onAppear {
                shown = 0
                withAnimation(.easeOut(duration: 0.9)) { shown = balance }
            }
            .onChange(of: balance) { _, v in
                withAnimation(.easeOut(duration: 0.5)) { shown = v }
            }
        }
    }

    struct CardBalance: View {
        var balance: Int
        var winter: Bool = false
        /// Compact height for onboarding stages so the card never covers labels.
        var maxHeight: CGFloat = 86
        @State private var shown = 0

        var body: some View {
            VirtualTimeCard(
                balance: shown,
                cardNumber: "4242 4242 4242 1200",
                skinId: "classic",
                allowsFlip: false,
                enablesMotion: false,
                animatesShine: true,
                maxLayoutHeight: maxHeight
            )
            .frame(width: max(120, maxHeight * 1.84), height: maxHeight)
            .clipped()
            .environment(\.winterAtmosphere, winter)
            .onAppear {
                shown = 0
                withAnimation(.easeOut(duration: 1.1)) { shown = balance }
            }
            .onChange(of: balance) { _, v in
                withAnimation(.easeOut(duration: 0.6)) { shown = v }
            }
        }
    }

    struct PayFlow: View {
        var compact: Bool = false
        @State private var step = 0
        @State private var balance = 60
        @Environment(\.accessibilityReduceMotion) private var reduceMotion

        var body: some View {
            ZStack {
                if compact {
                    CardBalance(balance: balance, maxHeight: 52)
                        .opacity(0.28)
                        .offset(y: 36)
                        .allowsHitTesting(false)
                }

                VStack(spacing: compact ? 12 : 14) {
                    if !compact {
                        CardBalance(balance: balance, maxHeight: 86)
                    }
                    HStack(spacing: 8) {
                        ForEach([1, 5, 10], id: \.self) { m in
                            Text("\(m)")
                                .font(.system(size: compact ? 13 : 14, weight: .bold, design: .rounded))
                                .foregroundStyle(step >= 1 && m == 5 ? .black : .white)
                                .frame(width: 44, height: compact ? 32 : 36)
                                .background(
                                    (step >= 1 && m == 5 ? TimepayTheme.accentCyan : Color.white.opacity(0.12)),
                                    in: Capsule()
                                )
                        }
                    }
                    payPhaseLabel
                        .font(.system(size: compact ? 15 : 14, weight: .semibold, design: .rounded))
                        .foregroundStyle(.white.opacity(0.9))
                        .padding(.top, compact ? 4 : 0)
                        .animation(TimepayMotion.hero, value: step)
                }
                .zIndex(1)
            }
            .frame(maxWidth: .infinity)
            .onAppear { run() }
        }

        @ViewBuilder
        private var payPhaseLabel: some View {
            Group {
                if step < 2 {
                    Label("Volume ↑↑", systemImage: "speaker.wave.2.fill")
                } else if step < 3 {
                    Label("Face ID", systemImage: "faceid")
                } else {
                    Label("Erfolg", systemImage: "checkmark.circle.fill")
                        .foregroundStyle(TimepayTheme.success)
                }
            }
            .contentTransition(.symbolEffect(.replace))
        }

        private func run() {
            step = 0
            balance = 60
            let d: Double = reduceMotion ? 0.35 : 0.7
            DispatchQueue.main.asyncAfter(deadline: .now() + d) {
                withAnimation { step = 1 }
                DispatchQueue.main.asyncAfter(deadline: .now() + d) {
                    withAnimation { step = 2 }
                    DispatchQueue.main.asyncAfter(deadline: .now() + d) {
                        withAnimation {
                            step = 3
                            balance = 55
                        }
                        PaymentHaptics.success()
                    }
                }
            }
        }
    }

    struct FreezeCard: View {
        @State private var frozen = false
        var body: some View {
            ZStack {
                CardBalance(balance: 90)
                    .blur(radius: frozen ? 0.4 : 0)
                if frozen {
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .fill(Color.cyan.opacity(0.12))
                        .overlay {
                            VStack(spacing: 6) {
                                Image(systemName: "snowflake")
                                    .font(.system(size: 28, weight: .semibold))
                                    .foregroundStyle(TimepayTheme.accentCyan)
                                Text("00:45:12")
                                    .font(.system(size: 22, weight: .bold, design: .rounded).monospacedDigit())
                                    .foregroundStyle(.white)
                            }
                        }
                        .padding(.horizontal, 8)
                }
            }
            .onAppear {
                frozen = false
                withAnimation(.easeInOut(duration: 0.9).delay(0.35)) { frozen = true }
            }
        }
    }

    struct CoolingDemo: View {
        @State private var left = 5
        var body: some View {
            VStack(spacing: 10) {
                Text("10 Min reserviert")
                    .font(.system(size: 14, weight: .semibold, design: .rounded))
                    .foregroundStyle(.white)
                Text("0:0\(max(0, left))")
                    .font(.system(size: 40, weight: .bold, design: .rounded).monospacedDigit())
                    .foregroundStyle(TimepayTheme.accentCyan)
                Text(left == 0 ? "Jetzt bezahlen" : "Cooling…")
                    .font(.system(size: 13, weight: .bold, design: .rounded))
                    .foregroundStyle(left == 0 ? TimepayTheme.success : TimepayTheme.textSecondary)
            }
            .onAppear {
                left = 5
                tick()
            }
        }
        private func tick() {
            guard left > 0 else { return }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.55) {
                left -= 1
                tick()
            }
        }
    }

    struct QuestDemo: View {
        @State private var done = false
        var body: some View {
            HStack(spacing: 12) {
                Image(systemName: done ? "checkmark.circle.fill" : "book.fill")
                    .foregroundStyle(done ? TimepayTheme.success : TimepayTheme.accentCyan)
                    .font(.system(size: 22, weight: .semibold))
                VStack(alignment: .leading, spacing: 2) {
                    Text("Bibel lesen")
                        .font(.system(size: 16, weight: .semibold, design: .rounded))
                        .foregroundStyle(.white)
                    Text(done ? "+15 Min gutgeschrieben" : "Quest · +15 Min")
                        .font(.system(size: 12, weight: .medium, design: .rounded))
                        .foregroundStyle(done ? TimepayTheme.success : TimepayTheme.textSecondary)
                }
                Spacer()
            }
            .padding(16)
            .background(Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .onAppear {
                done = false
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
                    withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) { done = true }
                    PaymentHaptics.success()
                }
            }
        }
    }

    struct SavingsDemo: View {
        @State private var main = 80
        @State private var save = 20
        var body: some View {
            HStack(spacing: 16) {
                pile("Hauptkonto", main)
                Image(systemName: "arrow.right")
                    .foregroundStyle(TimepayTheme.accentCyan)
                pile("Sparkonto", save)
            }
            .onAppear {
                main = 80; save = 20
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
                    withAnimation(.spring(response: 0.5, dampingFraction: 0.8)) {
                        main = 60; save = 40
                    }
                }
            }
        }
        private func pile(_ title: String, _ n: Int) -> some View {
            VStack(spacing: 6) {
                Text(title).font(.system(size: 11, weight: .bold, design: .rounded)).foregroundStyle(TimepayTheme.textSecondary)
                Text("\(n)").font(.system(size: 28, weight: .bold, design: .rounded)).foregroundStyle(.white)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 16)
            .background(Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
    }

    struct PreBookDemo: View {
        @State private var phase = 0
        var body: some View {
            VStack(spacing: 10) {
                Text(phase == 0 ? "100 Min planen" : phase == 1 ? "80 Min bezahlt (−20%)" : "JETZT EINLÖSEN")
                    .font(.system(size: 15, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                if phase >= 1 {
                    Text("Vorbestellerrabatt aktiv")
                        .font(.system(size: 12, weight: .medium, design: .rounded))
                        .foregroundStyle(TimepayTheme.accentCyan)
                }
                if phase >= 2 {
                    Text("01:39:42")
                        .font(.system(size: 28, weight: .bold, design: .rounded).monospacedDigit())
                        .foregroundStyle(TimepayTheme.success)
                }
            }
            .onAppear {
                phase = 0
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.7) { withAnimation { phase = 1 } }
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { withAnimation { phase = 2 } }
            }
        }
    }

    struct ScheduleDemo: View {
        var body: some View {
            HStack(spacing: 6) {
                ForEach(["Mo", "Di", "Mi", "Do", "Fr"], id: \.self) { d in
                    VStack(spacing: 6) {
                        Text(d).font(.system(size: 10, weight: .bold, design: .rounded)).foregroundStyle(TimepayTheme.textSecondary)
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .fill(TimepayTheme.accentCyan.opacity(0.55))
                            .frame(width: 36, height: 48)
                    }
                }
            }
        }
    }

    struct ShieldDemo: View {
        @State private var locked = false
        var body: some View {
            Image(systemName: locked ? "lock.shield.fill" : "lock.shield")
                .font(.system(size: 56, weight: .semibold))
                .foregroundStyle(TimepayTheme.accentCyan)
                .scaleEffect(locked ? 1.08 : 0.92)
                .onAppear {
                    locked = false
                    withAnimation(.spring(response: 0.5, dampingFraction: 0.7).delay(0.4)) { locked = true }
                }
        }
    }

    struct WinterDemo: View {
        var body: some View {
            ZStack {
                CardBalance(balance: 45, winter: true)
                WinterSnowOverlay(intensity: 18)
                    .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                    .frame(height: 160)
                    .allowsHitTesting(false)
            }
        }
    }
}
