import SwiftUI

/// Interactive TIMEPAY card: gyro tilt, swipe-to-flip back, smooth shine, haptics.
struct VirtualTimeCard: View {
    let balance: Int
    let cardNumber: String

    @StateObject private var motion = CardMotion()
    @State private var displayed = 0
    @State private var flipped = false
    @State private var dragRotate: Double = 0

    private var last4: String {
        let digits = cardNumber.filter(\.isNumber)
        return String(digits.suffix(4))
    }

    var body: some View {
        ZStack {
            front
                .opacity(flipped ? 0 : 1)
                .rotation3DEffect(.degrees(flipped ? 180 : 0), axis: (x: 0, y: 1, z: 0), perspective: 0.65)

            back
                .opacity(flipped ? 1 : 0)
                .rotation3DEffect(.degrees(flipped ? 0 : -180), axis: (x: 0, y: 1, z: 0), perspective: 0.65)
        }
        .frame(height: 210)
        .rotation3DEffect(
            .degrees(flipped ? 0 : motion.roll * 12 + dragRotate * 0.15),
            axis: (x: 0, y: 1, z: 0),
            perspective: 0.7
        )
        .rotation3DEffect(
            .degrees(flipped ? 0 : -motion.pitch * 10),
            axis: (x: 1, y: 0, z: 0),
            perspective: 0.7
        )
        .shadow(color: TimepayTheme.accentBlue.opacity(0.28), radius: 26, y: 12)
        .gesture(flipGesture)
        .onAppear {
            motion.start()
            displayed = 0
            animateCount(to: balance)
            PaymentHaptics.soft()
        }
        .onDisappear { motion.stop() }
        .onChange(of: balance) { _, newValue in animateCount(to: newValue) }
    }

    private var flipGesture: some Gesture {
        DragGesture(minimumDistance: 24)
            .onChanged { value in
                if !flipped {
                    dragRotate = Double(value.translation.width / 6).clamped(to: -40...40)
                }
            }
            .onEnded { value in
                dragRotate = 0
                let shouldFlip = abs(value.translation.width) > 80 || abs(value.predictedEndTranslation.width) > 140
                guard shouldFlip else {
                    PaymentHaptics.soft()
                    return
                }
                PaymentHaptics.medium()
                withAnimation(.spring(response: 0.55, dampingFraction: 0.82)) {
                    flipped.toggle()
                }
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.28) {
                    PaymentHaptics.rigid()
                }
            }
    }

    private var front: some View {
        TimelineView(.animation(minimumInterval: 1 / 30, paused: false)) { context in
            let t = context.date.timeIntervalSinceReferenceDate
            let phase = (t.truncatingRemainder(dividingBy: 3.8)) / 3.8
            let glow = 0.5 + 0.5 * sin(t * 1.35)
            cardChrome(sweep: phase, glow: glow) {
                frontContent
            }
        }
    }

    private var back: some View {
        cardChrome(sweep: 0.35, glow: 0.4) {
            VStack(alignment: .leading, spacing: 14) {
                Text("TIMEPAY")
                    .font(.system(size: 13, weight: .bold, design: .rounded))
                    .tracking(2)
                    .foregroundStyle(.white.opacity(0.7))

                Text("Konto-Details")
                    .font(.system(size: 22, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)

                VStack(alignment: .leading, spacing: 8) {
                    infoRow("Kartennummer", formattedCardNumber)
                    infoRow("Guthaben", "\(balance) Minuten")
                    infoRow("Typ", "Virtual Time Card")
                    infoRow("Status", "Aktiv")
                }

                Spacer()

                Text("Wischen zum Umdrehen")
                    .font(.system(size: 12, weight: .medium, design: .rounded))
                    .foregroundStyle(.white.opacity(0.45))
            }
            .padding(22)
        }
    }

    private var frontContent: some View {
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
                        .foregroundStyle(TimepayTheme.accentCyan.opacity(0.85))
                }
                .padding(.leading, 54)
                Spacer()
                Image(systemName: "wave.3.right")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(TimepayTheme.accentCyan)
            }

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
        .overlay(alignment: .topLeading) {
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
                .padding(22)
        }
    }

    private func cardChrome<Content: View>(sweep: Double, glow: Double, @ViewBuilder content: () -> Content) -> some View {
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
                .fill(.ultraThinMaterial.opacity(0.5))

            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .fill(
                    LinearGradient(
                        stops: [
                            .init(color: .clear, location: max(0, sweep - 0.22)),
                            .init(color: Color.white.opacity(0.10 + 0.08 * glow), location: max(0, sweep - 0.06)),
                            .init(color: Color.white.opacity(0.3), location: sweep),
                            .init(color: TimepayTheme.accentCyan.opacity(0.1), location: min(1, sweep + 0.08)),
                            .init(color: .clear, location: min(1, sweep + 0.28))
                        ],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                )
                .blendMode(.screen)

            content()

            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .strokeBorder(TimepayTheme.glassStrokeGradient, lineWidth: 1.2)
        }
    }

    private func infoRow(_ title: String, _ value: String) -> some View {
        HStack {
            Text(title)
                .foregroundStyle(.white.opacity(0.5))
            Spacer()
            Text(value)
                .foregroundStyle(.white)
                .multilineTextAlignment(.trailing)
        }
        .font(.system(size: 13, weight: .medium, design: .rounded))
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
        guard delta != 0 else { displayed = target; return }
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

private extension Double {
    func clamped(to range: ClosedRange<Double>) -> Double {
        min(max(self, range.lowerBound), range.upperBound)
    }
}
