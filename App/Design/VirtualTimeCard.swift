import SwiftUI

/// Interactive TIMEPAY card: gyro tilt, drag-to-flip (follows finger, both directions).
struct VirtualTimeCard: View {
    let balance: Int
    let cardNumber: String

    /// ISO ID-1 credit-card aspect (85.60 × 53.98 mm).
    private let cardAspect: CGFloat = 1.586

    @StateObject private var motion = CardMotion()
    @State private var displayed = 0
    /// Settled rotation in degrees (multiples of 180).
    @State private var baseDegrees: Double = 0
    /// Live drag delta while finger is down.
    @State private var dragDegrees: Double = 0
    @State private var crossedMid = false

    private var degrees: Double { baseDegrees + dragDegrees }

    private var last4: String {
        let digits = cardNumber.filter(\.isNumber)
        return String(digits.suffix(4))
    }

    var body: some View {
        GeometryReader { geo in
            let width = geo.size.width
            let height = width / cardAspect

            ZStack {
                face(isFront: true) {
                    frontContent
                }
                .rotation3DEffect(.degrees(degrees), axis: (x: 0, y: 1, z: 0), perspective: 0.72)
                .opacity(isFacingCamera(degrees) ? 1 : 0)
                .allowsHitTesting(isFacingCamera(degrees))

                face(isFront: false) {
                    backContent
                }
                .rotation3DEffect(.degrees(degrees + 180), axis: (x: 0, y: 1, z: 0), perspective: 0.72)
                .opacity(isFacingCamera(degrees + 180) ? 1 : 0)
                .allowsHitTesting(isFacingCamera(degrees + 180))
            }
            .frame(width: width, height: height)
            .rotation3DEffect(
                .degrees(motion.roll * 10),
                axis: (x: 0, y: 1, z: 0),
                perspective: 0.75
            )
            .rotation3DEffect(
                .degrees(-motion.pitch * 8),
                axis: (x: 1, y: 0, z: 0),
                perspective: 0.75
            )
            .shadow(color: TimepayTheme.accentBlue.opacity(0.26), radius: 20, y: 10)
            .gesture(flipGesture(cardWidth: width))
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
        }
        .aspectRatio(cardAspect, contentMode: .fit)
        .frame(maxHeight: 176)
        .onAppear {
            motion.start()
            displayed = 0
            animateCount(to: balance)
            PaymentHaptics.soft()
        }
        .onDisappear { motion.stop() }
        .onChange(of: balance) { _, newValue in animateCount(to: newValue) }
    }

    private func flipGesture(cardWidth: CGFloat) -> some Gesture {
        let sensitivity = 180.0 / max(120.0, Double(cardWidth) * 0.72)
        return DragGesture(minimumDistance: 8)
            .onChanged { value in
                // Finger right → positive degrees (same visual direction).
                dragDegrees = Double(value.translation.width) * sensitivity
                let mid = abs(dragDegrees)
                if mid >= 90, !crossedMid {
                    crossedMid = true
                    PaymentHaptics.light()
                } else if mid < 70 {
                    crossedMid = false
                }
            }
            .onEnded { value in
                let velocity = Double(value.predictedEndTranslation.width - value.translation.width)
                let projected = baseDegrees + Double(value.translation.width) * sensitivity + velocity * sensitivity * 0.35
                let target = (projected / 180.0).rounded() * 180.0
                let willFlip = abs(target - baseDegrees) >= 90

                withAnimation(.spring(response: 0.42, dampingFraction: 0.86)) {
                    baseDegrees = target
                    dragDegrees = 0
                }
                crossedMid = false

                if willFlip {
                    PaymentHaptics.medium()
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.22) {
                        PaymentHaptics.rigid()
                    }
                } else {
                    PaymentHaptics.soft()
                }

                // Keep angle from growing forever.
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                    baseDegrees = baseDegrees.truncatingRemainder(dividingBy: 360)
                    if baseDegrees < 0 { baseDegrees += 360 }
                    // Normalize so front ≈ 0 or back ≈ 180.
                    if abs(baseDegrees - 360) < 0.5 { baseDegrees = 0 }
                }
            }
    }

    private func isFacingCamera(_ deg: Double) -> Bool {
        var n = deg.truncatingRemainder(dividingBy: 360)
        if n < 0 { n += 360 }
        return n <= 90 || n >= 270
    }

    private func face<Content: View>(isFront: Bool, @ViewBuilder content: () -> Content) -> some View {
        TimelineView(.animation(minimumInterval: 1 / 30, paused: !isFront)) { context in
            let t = context.date.timeIntervalSinceReferenceDate
            let phase = isFront ? (t.truncatingRemainder(dividingBy: 3.8)) / 3.8 : 0.35
            let glow = isFront ? (0.5 + 0.5 * sin(t * 1.35)) : 0.4
            cardChrome(sweep: phase, glow: glow) {
                content()
            }
        }
    }

    private var frontContent: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("TIMEPAY")
                        .font(.system(size: 12, weight: .bold, design: .rounded))
                        .tracking(2.2)
                        .foregroundStyle(.white.opacity(0.75))
                    Text("VIRTUAL TIME")
                        .font(.system(size: 9, weight: .semibold, design: .rounded))
                        .tracking(1.1)
                        .foregroundStyle(TimepayTheme.accentCyan.opacity(0.85))
                }
                .padding(.leading, 46)
                Spacer()
                Image(systemName: "wave.3.right")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(TimepayTheme.accentCyan)
            }

            Spacer(minLength: 4)

            Text(formattedCardNumber)
                .font(.system(size: 15, weight: .semibold, design: .monospaced))
                .foregroundStyle(.white.opacity(0.92))
                .tracking(1.2)
                .minimumScaleFactor(0.75)
                .lineLimit(1)

            HStack(alignment: .bottom) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("GUTHABEN")
                        .font(.system(size: 9, weight: .bold, design: .rounded))
                        .tracking(1.3)
                        .foregroundStyle(.white.opacity(0.45))
                    HStack(alignment: .firstTextBaseline, spacing: 5) {
                        Text("\(displayed)")
                            .font(.system(size: 32, weight: .bold, design: .rounded))
                            .foregroundStyle(.white)
                            .contentTransition(.numericText())
                        Text("MIN")
                            .font(.system(size: 11, weight: .bold, design: .rounded))
                            .foregroundStyle(TimepayTheme.accentCyan.opacity(0.9))
                            .padding(.bottom, 4)
                    }
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 3) {
                    Text("VALID")
                        .font(.system(size: 8, weight: .bold, design: .rounded))
                        .foregroundStyle(.white.opacity(0.4))
                    Text("∞")
                        .font(.system(size: 14, weight: .semibold, design: .rounded))
                        .foregroundStyle(.white.opacity(0.75))
                    Text("••\(last4)")
                        .font(.system(size: 11, weight: .medium, design: .monospaced))
                        .foregroundStyle(.white.opacity(0.55))
                }
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 16)
        .overlay(alignment: .topLeading) {
            RoundedRectangle(cornerRadius: 5, style: .continuous)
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
                .frame(width: 36, height: 26)
                .overlay {
                    RoundedRectangle(cornerRadius: 5, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.35), lineWidth: 0.8)
                }
                .padding(.horizontal, 18)
                .padding(.vertical, 16)
        }
    }

    private var backContent: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("TIMEPAY")
                .font(.system(size: 12, weight: .bold, design: .rounded))
                .tracking(2)
                .foregroundStyle(.white.opacity(0.7))

            Text("Konto-Details")
                .font(.system(size: 18, weight: .bold, design: .rounded))
                .foregroundStyle(.white)

            VStack(alignment: .leading, spacing: 6) {
                infoRow("Kartennummer", formattedCardNumber)
                infoRow("Guthaben", "\(balance) Minuten")
                infoRow("Typ", "Virtual Time Card")
                infoRow("Status", "Aktiv")
            }

            Spacer(minLength: 0)

            Text("Wischen zum Umdrehen")
                .font(.system(size: 11, weight: .medium, design: .rounded))
                .foregroundStyle(.white.opacity(0.45))
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 16)
    }

    private func cardChrome<Content: View>(sweep: Double, glow: Double, @ViewBuilder content: () -> Content) -> some View {
        ZStack {
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(Color.black.opacity(0.3))
                .offset(y: 8)
                .blur(radius: 10)

            RoundedRectangle(cornerRadius: 16, style: .continuous)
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

            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(.ultraThinMaterial.opacity(0.45))

            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(
                    LinearGradient(
                        stops: [
                            .init(color: .clear, location: max(0, sweep - 0.22)),
                            .init(color: Color.white.opacity(0.10 + 0.08 * glow), location: max(0, sweep - 0.06)),
                            .init(color: Color.white.opacity(0.28), location: sweep),
                            .init(color: TimepayTheme.accentCyan.opacity(0.1), location: min(1, sweep + 0.08)),
                            .init(color: .clear, location: min(1, sweep + 0.28))
                        ],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                )
                .blendMode(.screen)

            content()

            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(TimepayTheme.glassStrokeGradient, lineWidth: 1.1)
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
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .font(.system(size: 12, weight: .medium, design: .rounded))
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
