import SwiftUI
import SwiftData

struct LuckWheelView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var rotation: Double = 0
    @State private var spinning = false
    @State private var result: LuckWheelPrize?
    @State private var resultMessage = ""
    @State private var showResult = false
    @State private var tick = Date()

    private let prizes = LuckWheelPrize.allCases
    private let timer = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    private var canSpin: Bool { LuckWheelService.canSpin && !spinning }

    var body: some View {
        NavigationStack {
            ZStack {
                LiquidGlassBackground()
                ScrollView(showsIndicators: false) {
                    VStack(spacing: 22) {
                        Text("TIMEPAY Glücksrad")
                            .font(.system(size: 26, weight: .bold, design: .rounded))
                            .foregroundStyle(.white)
                        Text("Ein Dreh alle 24 Stunden — immer ein Gewinn, kein Einsatz.")
                            .font(.system(size: 13, weight: .medium, design: .rounded))
                            .foregroundStyle(TimepayTheme.textSecondary)
                            .multilineTextAlignment(.center)

                        ZStack {
                            wheel
                                .rotationEffect(.degrees(rotation))
                            // Pointer
                            Image(systemName: "arrowtriangle.down.fill")
                                .font(.system(size: 28, weight: .bold))
                                .foregroundStyle(TimepayTheme.accentCyan)
                                .offset(y: -148)
                                .shadow(color: .black.opacity(0.4), radius: 4, y: 2)
                        }
                        .frame(height: 320)
                        .padding(.vertical, 8)

                        if canSpin {
                            Button {
                                spin()
                            } label: {
                                Text("Drehen")
                                    .font(.system(size: 17, weight: .bold, design: .rounded))
                                    .foregroundStyle(.black)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 15)
                                    .background(TimepayTheme.accentCyan, in: Capsule())
                            }
                            .buttonStyle(GlassPrimaryButtonStyle())
                            .disabled(spinning)
                        } else {
                            VStack(spacing: 6) {
                                Text("Nächster Dreh")
                                    .font(.system(size: 13, weight: .semibold, design: .rounded))
                                    .foregroundStyle(TimepayTheme.textSecondary)
                                Text(cooldownLabel)
                                    .font(.system(size: 20, weight: .bold, design: .rounded).monospacedDigit())
                                    .foregroundStyle(.white)
                                    .padding(.horizontal, 14)
                                    .padding(.vertical, 8)
                                    .background(
                                        Capsule()
                                            .fill(TimepayTheme.accentCyan.opacity(0.2))
                                            .overlay(Capsule().strokeBorder(TimepayTheme.accentCyan.opacity(0.45), lineWidth: 1))
                                    )
                            }
                        }

                        if showResult, let result {
                            GlassCard(padding: 16, corner: 20) {
                                VStack(spacing: 8) {
                                    Image(systemName: result.symbol)
                                        .font(.system(size: 28, weight: .semibold))
                                        .foregroundStyle(TimepayTheme.accentCyan)
                                    Text("Gewinn: \(result.title)")
                                        .font(.system(size: 18, weight: .bold, design: .rounded))
                                        .foregroundStyle(.white)
                                    Text(resultMessage)
                                        .font(.system(size: 13, weight: .medium, design: .rounded))
                                        .foregroundStyle(TimepayTheme.textSecondary)
                                        .multilineTextAlignment(.center)
                                }
                                .frame(maxWidth: .infinity)
                            }
                            .transition(.scale.combined(with: .opacity))
                        }
                    }
                    .padding(20)
                    .padding(.bottom, 28)
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Fertig") { dismiss() }
                        .foregroundStyle(TimepayTheme.accentCyan)
                }
            }
        }
        .preferredColorScheme(.dark)
        .onReceive(timer) { tick = $0 }
    }

    private var cooldownLabel: String {
        let rem = LuckWheelService.cooldownRemaining
        let h = Int(rem) / 3600
        let m = (Int(rem) % 3600) / 60
        let s = Int(rem) % 60
        return String(format: "%02d:%02d:%02d", h, m, s)
    }

    private var wheel: some View {
        let count = Double(prizes.count)
        return ZStack {
            Circle()
                .fill(
                    RadialGradient(
                        colors: [Color.white.opacity(0.12), Color.black.opacity(0.45)],
                        center: .center,
                        startRadius: 10,
                        endRadius: 150
                    )
                )
                .frame(width: 300, height: 300)
                .overlay(Circle().strokeBorder(TimepayTheme.accentCyan.opacity(0.45), lineWidth: 3))

            ForEach(Array(prizes.enumerated()), id: \.element.id) { index, prize in
                let start = Double(index) / count * 360.0
                let mid = start + 180.0 / count
                WheelSlice(color: sliceColor(index))
                    .rotationEffect(.degrees(start))
                VStack(spacing: 2) {
                    Image(systemName: prize.symbol)
                        .font(.system(size: 11, weight: .bold))
                    Text(prize.title)
                        .font(.system(size: 8, weight: .bold, design: .rounded))
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }
                .foregroundStyle(.white)
                .frame(width: 64)
                .rotationEffect(.degrees(mid))
                .offset(
                    x: cos((mid - 90) * .pi / 180) * 98,
                    y: sin((mid - 90) * .pi / 180) * 98
                )
            }

            Circle()
                .fill(TimepayTheme.accentCyan)
                .frame(width: 36, height: 36)
                .overlay(
                    Text("TP")
                        .font(.system(size: 11, weight: .black, design: .rounded))
                        .foregroundStyle(.black)
                )
        }
        .frame(width: 300, height: 300)
    }

    private func sliceColor(_ index: Int) -> Color {
        let palette: [Color] = [
            TimepayTheme.accentCyan.opacity(0.35),
            TimepayTheme.accentBlue.opacity(0.35),
            Color.green.opacity(0.28),
            Color.orange.opacity(0.28),
            Color.purple.opacity(0.28),
            Color.pink.opacity(0.25)
        ]
        return palette[index % palette.count]
    }

    private func spin() {
        guard canSpin else { return }
        spinning = true
        showResult = false
        result = nil
        PaymentHaptics.medium()

        let prize = LuckWheelService.pickPrize()
        let count = Double(prizes.count)
        let index = Double(prizes.firstIndex(of: prize) ?? 0)
        // Pointer at top; slice mid-angle should land under pointer.
        let sliceMid = (index + 0.5) / count * 360.0
        let target = 360 * 6 + (360.0 - sliceMid)
        let duration = reduceMotion ? 0.6 : 4.2

        withAnimation(.timingCurve(0.12, 0.75, 0.08, 1.0, duration: duration)) {
            rotation += target
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + duration + 0.08) {
            let granted = LuckWheelService.grant(prize, in: modelContext)
            LuckWheelService.markSpun()
            result = prize
            resultMessage = granted.message
            showResult = true
            spinning = false
            PaymentHaptics.successCascade()
            if PaymentService.shared.settings(in: modelContext).soundEnabled {
                PaymentSoundPlayer.shared.playSuccess()
            }
        }
    }
}

private struct WheelSlice: View {
    var color: Color
    var body: some View {
        GeometryReader { geo in
            Path { path in
                let r = min(geo.size.width, geo.size.height) / 2
                let c = CGPoint(x: geo.size.width / 2, y: geo.size.height / 2)
                let sweep = 360.0 / Double(LuckWheelPrize.allCases.count)
                path.move(to: c)
                path.addArc(
                    center: c,
                    radius: r,
                    startAngle: .degrees(-90),
                    endAngle: .degrees(-90 + sweep),
                    clockwise: false
                )
                path.closeSubpath()
            }
            .fill(color)
        }
        .frame(width: 300, height: 300)
    }
}
