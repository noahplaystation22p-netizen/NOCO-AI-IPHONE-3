import SwiftUI

/// Interactive TIMEPAY card: gyro tilt, drag-to-flip, tap opens shop.
struct VirtualTimeCard: View {
    let balance: Int
    let cardNumber: String
    var skinId: String = "classic"
    var allowsFlip: Bool = true
    var enablesMotion: Bool = true
    /// Pause shine TimelineView (shop lists) to keep scroll/taps snappy.
    var animatesShine: Bool = true
    /// Cap card height (onboarding uses ~64–90; home uses default 176).
    var maxLayoutHeight: CGFloat = 176
    var onTap: (() -> Void)? = nil

    /// Slightly wider than ISO ID-1 for phone layout (same height budget).
    private let cardAspect: CGFloat = 1.84

    @StateObject private var motion = CardMotion()
    @State private var displayed = 0
    @State private var baseDegrees: Double = 0
    @State private var dragDegrees: Double = 0
    @State private var crossedMid = false
    @State private var dragMoved = false

    private var degrees: Double { baseDegrees + dragDegrees }
    private var skin: CardSkin { CardCatalog.skin(id: skinId) }
    @Environment(\.winterAtmosphere) private var winterAtmosphere

    private var last4: String {
        let digits = cardNumber.filter(\.isNumber)
        return String(digits.suffix(4))
    }

    private var primaryText: Color {
        skin.metallic && (skin.id == "platinum" || skin.id == "pearl" || skin.id == "silver")
            ? Color(red: 0.12, green: 0.14, blue: 0.2)
            : .white
    }

    private var secondaryText: Color {
        primaryText.opacity(0.55)
    }

    var body: some View {
        GeometryReader { geo in
            let width = geo.size.width
            let height = width / cardAspect

            // Absolute-time shine — cosine ease so turnarounds stay smooth across tab switches / relaunch.
            Group {
                if animatesShine {
                    TimelineView(.animation(minimumInterval: 1.0 / 60.0, paused: false)) { context in
                        let t = context.date.timeIntervalSinceReferenceDate
                        cardFaces(
                            phase: Self.smoothSweep(at: t, period: 4.2),
                            glow: 0.52 + 0.38 * (0.5 + 0.5 * sin(t * (.pi * 2 / 4.2)))
                        )
                    }
                } else {
                    cardFaces(phase: 0.15, glow: 0.55)
                }
            }
            .frame(width: width, height: height)
            .rotation3DEffect(.degrees(enablesMotion ? motion.roll * 11 : 0), axis: (x: 0, y: 1, z: 0), perspective: 0.7)
            // Pitch barely moves — phone is usually already tipped forward.
            .rotation3DEffect(.degrees(enablesMotion ? -motion.pitch * 1.15 : 0), axis: (x: 1, y: 0, z: 0), perspective: 0.7)
            .shadow(color: skin.accent.opacity(0.28), radius: 22, y: 12)
            .shadow(color: Color.black.opacity(0.3), radius: 16, y: 10)
            // Frost is painted inside cardChrome so it rotates/flips with the card — no detached border.
            .modifier(CardInteractionModifier(enabled: allowsFlip || onTap != nil, gesture: cardGesture(cardWidth: width)))
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
        }
        .aspectRatio(cardAspect, contentMode: .fit)
        .frame(maxHeight: maxLayoutHeight)
        .frame(maxWidth: maxLayoutHeight >= 150 ? .infinity : maxLayoutHeight * cardAspect)
        .onAppear {
            baseDegrees = 0
            dragDegrees = 0
            if enablesMotion { motion.start() }
            if animatesShine {
                displayed = 0
                animateCount(to: balance)
            } else {
                displayed = balance
            }
        }
        .onDisappear { motion.stop() }
        .onChange(of: balance) { _, newValue in
            if animatesShine {
                animateCount(to: newValue)
            } else {
                displayed = newValue
            }
        }
        .onChange(of: skinId) { _, _ in
            withAnimation(TimepayMotion.soft) {}
        }
    }

    private func cardGesture(cardWidth: CGFloat) -> some Gesture {
        let sensitivity = 180.0 / max(120.0, Double(cardWidth) * 0.72)
        return DragGesture(minimumDistance: 0)
            .onChanged { value in
                let dist = hypot(value.translation.width, value.translation.height)
                if dist > 8 { dragMoved = true }
                guard allowsFlip, dragMoved else { return }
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
                let wasDrag = dragMoved
                dragMoved = false
                if !wasDrag {
                    if let onTap {
                        PaymentHaptics.light()
                        onTap()
                    }
                    return
                }
                guard allowsFlip else {
                    dragDegrees = 0
                    return
                }
                let velocity = Double(value.predictedEndTranslation.width - value.translation.width)
                let projected = baseDegrees + Double(value.translation.width) * sensitivity + velocity * sensitivity * 0.35
                let target = (projected / 180.0).rounded() * 180.0
                let willFlip = abs(target - baseDegrees) >= 90

                withAnimation(TimepayMotion.settle) {
                    baseDegrees = target
                    dragDegrees = 0
                }
                crossedMid = false

                if willFlip {
                    PaymentHaptics.medium()
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.22) { PaymentHaptics.rigid() }
                } else {
                    PaymentHaptics.soft()
                }

                DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                    baseDegrees = baseDegrees.truncatingRemainder(dividingBy: 360)
                    if baseDegrees < 0 { baseDegrees += 360 }
                    if abs(baseDegrees - 360) < 0.5 { baseDegrees = 0 }
                }
            }
    }

    private func isFacingCamera(_ deg: Double) -> Bool {
        var n = deg.truncatingRemainder(dividingBy: 360)
        if n < 0 { n += 360 }
        return n <= 90 || n >= 270
    }

    @ViewBuilder
    private func cardFaces(phase: Double, glow: Double) -> some View {
        ZStack {
            cardChrome(sweep: phase, glow: glow, holographic: true) { frontContent }
                .rotation3DEffect(.degrees(degrees), axis: (x: 0, y: 1, z: 0), perspective: 0.72)
                .opacity(isFacingCamera(degrees) ? 1 : 0)
                .allowsHitTesting(isFacingCamera(degrees))

            cardChrome(sweep: phase, glow: glow, holographic: false) { backContent }
                .rotation3DEffect(.degrees(degrees + 180), axis: (x: 0, y: 1, z: 0), perspective: 0.72)
                .opacity(isFacingCamera(degrees + 180) ? 1 : 0)
                .allowsHitTesting(isFacingCamera(degrees + 180))
        }
    }

    /// Cosine ping-pong (0→1→0) — velocity reaches 0 at the ends, no linear kink.
    private static func smoothSweep(at t: TimeInterval, period: Double) -> Double {
        let p = max(0.5, period)
        let u = t.truncatingRemainder(dividingBy: p) / p
        return 0.5 - 0.5 * cos(u * 2 * .pi)
    }

    private var frontContent: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("TIMEPAY")
                        .font(.system(size: 12, weight: .bold, design: .rounded))
                        .tracking(2.2)
                        .foregroundStyle(primaryText.opacity(0.78))
                    Text(skin.name.uppercased())
                        .font(.system(size: 9, weight: .semibold, design: .rounded))
                        .tracking(1.1)
                        .foregroundStyle(skin.accent.opacity(0.9))
                }
                .padding(.leading, 46)
                Spacer()
                Image(systemName: "wave.3.right")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(skin.accent)
            }

            Spacer(minLength: 4)

            Text(formattedCardNumber)
                .font(.system(size: 14, weight: .semibold, design: .rounded).monospacedDigit())
                .foregroundStyle(primaryText.opacity(0.92))
                .tracking(2.0)
                .kerning(1.1)
                .minimumScaleFactor(0.7)
                .lineLimit(1)
                .fixedSize(horizontal: false, vertical: true)

            HStack(alignment: .bottom) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("GUTHABEN")
                        .font(.system(size: 9, weight: .bold, design: .rounded))
                        .tracking(1.3)
                        .foregroundStyle(secondaryText)
                    HStack(alignment: .firstTextBaseline, spacing: 5) {
                        Text("\(displayed)")
                            .font(.system(size: 32, weight: .bold, design: .rounded).monospacedDigit())
                            .foregroundStyle(primaryText)
                            .contentTransition(.numericText())
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                        Text("MIN")
                            .font(.system(size: 11, weight: .bold, design: .rounded))
                            .foregroundStyle(skin.accent.opacity(0.95))
                            .padding(.bottom, 4)
                    }
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 3) {
                    Text("VALID")
                        .font(.system(size: 8, weight: .bold, design: .rounded))
                        .foregroundStyle(secondaryText.opacity(0.8))
                    Text("OPEN")
                        .font(.system(size: 11, weight: .bold, design: .rounded))
                        .foregroundStyle(primaryText.opacity(0.75))
                        .tracking(0.8)
                    Text("•• \(last4)")
                        .font(.system(size: 11, weight: .semibold, design: .rounded).monospacedDigit())
                        .foregroundStyle(secondaryText)
                        .tracking(0.6)
                }
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 16)
        .overlay(alignment: .topLeading) { chip }
    }

    private var chip: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 5, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [
                            Color(red: 0.92, green: 0.78, blue: 0.35),
                            Color(red: 0.72, green: 0.55, blue: 0.18),
                            Color(red: 0.85, green: 0.68, blue: 0.28)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
            // Contact pads
            VStack(spacing: 2) {
                ForEach(0..<3, id: \.self) { _ in
                    HStack(spacing: 2) {
                        ForEach(0..<3, id: \.self) { _ in
                            Rectangle()
                                .fill(Color.black.opacity(0.18))
                                .frame(width: 7, height: 4)
                        }
                    }
                }
            }
        }
        .frame(width: 36, height: 26)
        .overlay {
            RoundedRectangle(cornerRadius: 5, style: .continuous)
                .strokeBorder(Color.white.opacity(0.4), lineWidth: 0.8)
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 16)
    }

    private var backContent: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("TIMEPAY")
                .font(.system(size: 12, weight: .bold, design: .rounded))
                .tracking(2)
                .foregroundStyle(primaryText.opacity(0.7))

            Text(skin.name)
                .font(.system(size: 18, weight: .bold, design: .rounded))
                .foregroundStyle(primaryText)

            VStack(alignment: .leading, spacing: 6) {
                infoRow("Kartennummer", formattedCardNumber)
                infoRow("Guthaben", "\(balance) Minuten")
                infoRow("Typ", skin.tagline)
                infoRow("Status", "Aktiv")
            }

            Spacer(minLength: 0)

            Text(allowsFlip ? "Wischen zum Umdrehen · Tippen für Shop" : skin.name)
                .font(.system(size: 11, weight: .medium, design: .rounded))
                .foregroundStyle(secondaryText)
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 16)
    }

    private func cardChrome<Content: View>(
        sweep: Double,
        glow: Double,
        holographic: Bool,
        @ViewBuilder content: () -> Content
    ) -> some View {
        ZStack {
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(Color.black.opacity(0.32))
                .offset(y: 9)
                .blur(radius: 12)

            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(LinearGradient(colors: skin.gradient, startPoint: .topLeading, endPoint: .bottomTrailing))

            if skin.metallic {
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [Color.white.opacity(0.28), .clear, Color.white.opacity(0.1)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .blendMode(.overlay)
            }

            if holographic {
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(
                        AngularGradient(
                            colors: [
                                skin.accent.opacity(0.14),
                                Color.clear,
                                TimepayTheme.accentBlue.opacity(0.12),
                                Color.clear,
                                skin.accent.opacity(0.1)
                            ],
                            center: .center
                        )
                    )
                    .opacity(0.55)
                    .blendMode(.screen)
            }

            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(.ultraThinMaterial.opacity(skin.metallic ? 0.22 : 0.38))

            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(
                    LinearGradient(
                        stops: [
                            .init(color: .clear, location: max(0, sweep - 0.2)),
                            .init(color: Color.white.opacity(0.08 + 0.06 * glow), location: max(0, sweep - 0.05)),
                            .init(color: Color.white.opacity(0.36), location: sweep),
                            .init(color: skin.accent.opacity(0.16), location: min(1, sweep + 0.07)),
                            .init(color: .clear, location: min(1, sweep + 0.24))
                        ],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                )
                .blendMode(.screen)

            content()

            if winterAtmosphere {
                // Soft icy wash only — no snowcap bar over the card face.
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [
                                Color.white.opacity(0.22),
                                Color.cyan.opacity(0.06),
                                Color.clear
                            ],
                            startPoint: .top,
                            endPoint: .center
                        )
                    )
                    .blendMode(.screen)
                    .allowsHitTesting(false)
            }

            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .strokeBorder(
                    LinearGradient(
                        colors: winterAtmosphere
                            ? [Color.white.opacity(0.7), Color.cyan.opacity(0.25), Color.white.opacity(0.2)]
                            : [Color.white.opacity(0.55), Color.white.opacity(0.12), skin.accent.opacity(0.45)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: winterAtmosphere ? 1.05 : 1.2
                )
        }
    }

    private func infoRow(_ title: String, _ value: String) -> some View {
        HStack {
            Text(title).foregroundStyle(secondaryText)
            Spacer()
            Text(value)
                .foregroundStyle(primaryText)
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

private struct CardInteractionModifier<G: Gesture>: ViewModifier {
    var enabled: Bool
    var gesture: G

    func body(content: Content) -> some View {
        if enabled {
            content.gesture(gesture)
        } else {
            content
        }
    }
}
