import SwiftUI

/// TIMEPAY virtual card — liquid glass, PAN-style number, animated balance.
struct VirtualTimeCard: View {
    let balance: Int
    let cardNumber: String

    @State private var shine = false
    @State private var displayed = 0
    @State private var breathe = false
    @State private var tilt = false

    private var last4: String {
        let digits = cardNumber.filter(\.isNumber)
        return String(digits.suffix(4))
    }

    var body: some View {
        ZStack {
            // Depth shadow plate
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
                .fill(.ultraThinMaterial.opacity(0.42))

            // Holographic sweep
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [
                            Color.white.opacity(shine ? 0.28 : 0.08),
                            TimepayTheme.accentCyan.opacity(0.12),
                            .clear,
                            TimepayTheme.accentBlue.opacity(0.1)
                        ],
                        startPoint: tilt ? .topLeading : .bottomTrailing,
                        endPoint: tilt ? .bottomTrailing : .topLeading
                    )
                )

            // Chip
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
                .shadow(color: TimepayTheme.accentCyan.opacity(breathe ? 0.25 : 0.08), radius: breathe ? 18 : 6)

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
                        .symbolEffect(.pulse, isActive: true)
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
        .frame(height: 210)
        .rotation3DEffect(.degrees(tilt ? 1.2 : -1.2), axis: (x: 0.2, y: 1, z: 0))
        .shadow(color: TimepayTheme.accentBlue.opacity(0.3), radius: 28, y: 14)
        .onAppear {
            displayed = 0
            withAnimation(.easeInOut(duration: 2.6).repeatForever(autoreverses: true)) {
                shine = true
                breathe = true
                tilt = true
            }
            animateCount(to: balance)
        }
        .onChange(of: balance) { _, newValue in
            animateCount(to: newValue)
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
