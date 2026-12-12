import SwiftUI

/// TIMEPAY virtual card — liquid glass, smooth looping shine (no snap).
struct VirtualTimeCard: View {
    let balance: Int
    let cardNumber: String

    @State private var displayed = 0
    @State private var breathe = false

    private var last4: String {
        let digits = cardNumber.filter(\.isNumber)
        return String(digits.suffix(4))
    }

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 30, paused: false)) { context in
            let t = context.date.timeIntervalSinceReferenceDate
            // Continuous 0…1 loop — no autoreverse snap
            let phase = (t.truncatingRemainder(dividingBy: 3.6)) / 3.6
            let sweep = phase
            let glow = 0.5 + 0.5 * sin(t * 1.4)

            cardBody(sweep: sweep, glow: glow)
        }
        .frame(height: 210)
        .shadow(color: TimepayTheme.accentBlue.opacity(0.3), radius: 28, y: 14)
        .onAppear {
            displayed = 0
            withAnimation(.easeInOut(duration: 2.8).repeatForever(autoreverses: true)) {
                breathe = true
            }
            animateCount(to: balance)
        }
        .onChange(of: balance) { _, newValue in
            animateCount(to: newValue)
        }
    }

    private func cardBody(sweep: Double, glow: Double) -> some View {
        ZStack {
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .fill(Color.black.opacity(0.35))
                .offset(y: 10)
                .blur(radius: 12)

            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [
                            Color(red: 0.10, green: 0.18, blue: 0.36),
                            Color(red: 0.04, green: 0.07, blue: 0.14),
                            Color(red: 0.08, green: 0.12, blue: 0.22)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )

            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .fill(.ultraThinMaterial.opacity(0.48))

            // Soft continuous specular band (moves L→R, fades at edges)
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .fill(
                    LinearGradient(
                        stops: [
                            .init(color: .clear, location: max(0, sweep - 0.22)),
                            .init(color: Color.white.opacity(0.10 + 0.08 * glow), location: max(0, sweep - 0.06)),
                            .init(color: Color.white.opacity(0.32), location: sweep),
                            .init(color: TimepayTheme.accentCyan.opacity(0.12), location: min(1, sweep + 0.08)),
                            .init(color: .clear, location: min(1, sweep + 0.28))
                        ],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                )
                .blendMode(.screen)

            VStack {
                HStack {
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [
                                    Color(red: 0.92, green: 0.78, blue: 0.35),
                                    Color(red: 0.72, green: 0.55, blue: 0.18)
                                ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .frame(width: 42, height: 32)
                        .overlay {
                            RoundedRectangle(cornerRadius: 6, style: .continuous)
                                .strokeBorder(Color.white.opacity(0.35), lineWidth: 0.8)
                        }
                    Spacer()
                }
                Spacer()
            }
            .padding(22)

            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .strokeBorder(TimepayTheme.glassStrokeGradient, lineWidth: 1.2)
                .shadow(color: TimepayTheme.accentCyan.opacity(0.08 + 0.18 * glow), radius: 8 + 10 * glow)

            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("TIMEPAY")
                            .font(.system(size: 13, weight: .bold, design: .rounded))
                            .tracking(2.4)
                            .foregroundStyle(.white.opacity(0.75))
                        Text("VIRTUAL TIME")
                            .font(.system(size: 10, weight: .semibold, design: .rounded))
                            .tracking(1.2)
                            .foregroundStyle(TimepayTheme.accentCyan.opacity(0.8))
                    }
                    Spacer()
                    Image(systemName: "wave.3.right")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(TimepayTheme.accentCyan)
                }
                .padding(.leading, 54)

                Spacer(minLength: 8)

                Text(formattedCardNumber)
                    .font(.system(size: 18, weight: .semibold, design: .monospaced))
                    .foregroundStyle(.white.opacity(0.92))
                    .tracking(1.5)

                HStack(alignment: .bottom) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("GUTHABEN")
                            .font(.system(size: 10, weight: .bold, design: .rounded))
                            .tracking(1.4)
                            .foregroundStyle(.white.opacity(0.45))
                        HStack(alignment: .firstTextBaseline, spacing: 6) {
                            Text("\(displayed)")
                                .font(.system(size: 40, weight: .bold, design: .rounded))
                                .foregroundStyle(.white)
                                .contentTransition(.numericText())
                            Text("MIN")
                                .font(.system(size: 13, weight: .bold, design: .rounded))
                                .foregroundStyle(TimepayTheme.accentCyan.opacity(0.9))
                                .padding(.bottom, 6)
                        }
                    }

                    Spacer()

                    VStack(alignment: .trailing, spacing: 4) {
                        Text("VALID")
                            .font(.system(size: 9, weight: .bold, design: .rounded))
                            .foregroundStyle(.white.opacity(0.4))
                        Text("∞")
                            .font(.system(size: 16, weight: .semibold, design: .rounded))
                            .foregroundStyle(.white.opacity(0.75))
                        Text("••\(last4)")
                            .font(.system(size: 12, weight: .medium, design: .monospaced))
                            .foregroundStyle(.white.opacity(0.55))
                    }
                }
            }
            .padding(22)
        }
    }

    private var formattedCardNumber: String {
        let digits = cardNumber.filter(\.isNumber)
        if digits.count >= 16 {
            let chunks = stride(from: 0, to: 16, by: 4).map { i -> String in
                let start = digits.index(digits.startIndex, offsetBy: i)
                let end = digits.index(start, offsetBy: 4)
                return String(digits[start..<end])
            }
            return chunks.joined(separator: "  ")
        }
        return cardNumber.isEmpty ? "••••  ••••  ••••  ••••" : cardNumber
    }

    private func animateCount(to target: Int) {
        let start = displayed
        let delta = target - start
        guard delta != 0 else {
            displayed = target
            return
        }
        let steps = min(abs(delta), 28)
        let stepDuration = 0.55 / Double(max(steps, 1))
        for i in 1...steps {
            DispatchQueue.main.asyncAfter(deadline: .now() + stepDuration * Double(i)) {
                withAnimation(.easeOut(duration: 0.1)) {
                    displayed = start + (delta * i) / steps
                }
            }
        }
    }
}
