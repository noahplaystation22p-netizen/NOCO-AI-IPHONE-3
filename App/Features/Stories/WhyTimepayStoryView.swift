import SwiftUI

/// „Warum TIMEPAY?“ — Stunden/Tag → Lebensjahre, stark animiert + Liquid Glass.
struct WhyTimepayStoryView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var page = 0
    @State private var hoursPerDay: Double = 2.0
    @State private var displayedYears: Double = 0
    @State private var hookSpin = false
    @State private var ringPulse = false
    @State private var lifeFill: CGFloat = 0
    @State private var comparePick = 2
    @State private var paid = false
    @State private var cardTilt = false
    @State private var floatY: CGFloat = 0

    private var lifetimeYears: Double {
        hoursPerDay * 365.0 * 80.0 / 24.0
    }

    private var lifetimeDays: Int {
        Int((hoursPerDay * 365.0).rounded())
    }

    var body: some View {
        StoryChrome(pageCount: 6, page: $page, onClose: { dismiss() }) { index in
            VStack(spacing: 18) {
                Spacer(minLength: 2)
                Group {
                    switch index {
                    case 0: hookPage
                    case 1: inputPage
                    case 2: yearsHeroPage
                    case 3: lifeBarPage
                    case 4: comparePage
                    default: solutionPage
                    }
                }
                .transition(.asymmetric(
                    insertion: .opacity.combined(with: .scale(scale: 0.96)).combined(with: .offset(y: 12)),
                    removal: .opacity
                ))
                Spacer(minLength: 2)
            }
        }
        .onChange(of: page) { _, new in
            PaymentHaptics.soft()
            switch new {
            case 1, 2:
                animateYears(to: lifetimeYears)
            case 3:
                lifeFill = 0
                withAnimation(.easeOut(duration: 1.35).delay(0.1)) {
                    lifeFill = 1
                }
                animateYears(to: lifetimeYears)
            case 4:
                hoursPerDay = Double(comparePick)
                animateYears(to: lifetimeYears)
            case 5:
                withAnimation(.easeInOut(duration: 2.2).repeatForever(autoreverses: true)) {
                    cardTilt = true
                }
            default:
                break
            }
        }
        .onChange(of: hoursPerDay) { _, _ in
            if page == 1 || page == 2 {
                animateYears(to: lifetimeYears)
            }
        }
        .onAppear {
            withAnimation(.easeInOut(duration: 2.8).repeatForever(autoreverses: true)) {
                hookSpin = true
                ringPulse = true
                floatY = -10
            }
        }
    }

    // MARK: - 0 Hook

    private var hookPage: some View {
        VStack(spacing: 18) {
            StoryStage(height: 300) {
                ZStack {
                    ForEach(0..<3, id: \.self) { i in
                        Circle()
                            .strokeBorder(
                                TimepayTheme.accentCyan.opacity(ringPulse ? 0.08 : 0.35 - Double(i) * 0.1),
                                lineWidth: 1.5
                            )
                            .frame(width: 120 + CGFloat(i) * 48, height: 120 + CGFloat(i) * 48)
                            .scaleEffect(ringPulse ? 1.12 : 0.92)
                            .rotation3DEffect(.degrees(hookSpin ? 12 : -8), axis: (x: 0.2, y: 1, z: 0))
                    }

                    // Hourglass / life orb
                    ZStack {
                        Circle()
                            .fill(.ultraThinMaterial)
                            .frame(width: 128, height: 128)
                            .overlay(Circle().strokeBorder(TimepayTheme.glassStrokeGradient, lineWidth: 1.4))
                            .shadow(color: TimepayTheme.accentBlue.opacity(0.45), radius: 24)

                        Image(systemName: "hourglass")
                            .font(.system(size: 46, weight: .medium))
                            .foregroundStyle(TimepayTheme.accentCyan)
                            .symbolEffect(.pulse, isActive: true)
                            .rotation3DEffect(.degrees(hookSpin ? 18 : -18), axis: (x: 0, y: 1, z: 0.2), perspective: 0.55)
                    }
                    .offset(y: floatY)

                    // Falling minute chips
                    ForEach(0..<6, id: \.self) { i in
                        Text("1 Min")
                            .font(.system(size: 11, weight: .bold, design: .rounded))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(.ultraThinMaterial, in: Capsule())
                            .overlay(Capsule().strokeBorder(Color.white.opacity(0.2), lineWidth: 1))
                            .foregroundStyle(TimepayTheme.danger)
                            .offset(
                                x: CGFloat([-70, -40, -10, 20, 45, 72][i]),
                                y: floatY + CGFloat([30, 55, 80, 50, 75, 40][i])
                            )
                            .opacity(ringPulse ? 0.25 : 0.95)
                            .rotation3DEffect(.degrees(Double(i * 10 - 25)), axis: (x: 0, y: 1, z: 0))
                    }
                }
            }

            StoryHeadline(
                title: "Lebenszeit tropft weg",
                subtitle: "Nicht in Minuten — in Jahren. TIMEPAY macht das sichtbar."
            )
        }
    }

    // MARK: - 1 Input hours

    private var inputPage: some View {
        VStack(spacing: 16) {
            StoryStage(height: 300) {
                VStack(spacing: 14) {
                    Text("Stunden / Tag")
                        .font(.system(size: 13, weight: .semibold, design: .rounded))
                        .foregroundStyle(TimepayTheme.textSecondary)

                    HStack(spacing: 18) {
                        stepButton("minus") {
                            hoursPerDay = max(0.5, hoursPerDay - 0.5)
                            PaymentHaptics.stepChange()
                        }

                        Text(hoursLabel)
                            .font(.system(size: 52, weight: .bold, design: .rounded).monospacedDigit())
                            .foregroundStyle(.white)
                            .contentTransition(.numericText())
                            .frame(minWidth: 110)
                            .scaleEffect(1 + (hoursPerDay - 2) * 0.03)

                        stepButton("plus") {
                            hoursPerDay = min(6, hoursPerDay + 0.5)
                            PaymentHaptics.stepChange()
                        }
                    }

                    Slider(value: $hoursPerDay, in: 0.5...6, step: 0.5)
                        .tint(TimepayTheme.accentCyan)
                        .padding(.horizontal, 20)

                    Text("≈ \(lifetimeDays) Tage / Jahr nur Handy")
                        .font(.system(size: 14, weight: .medium, design: .rounded))
                        .foregroundStyle(TimepayTheme.accentCyan)
                        .contentTransition(.numericText())
                }
                .padding(.horizontal, 12)
            }

            StoryHeadline(
                title: "Wie viel ist dein Alltag?",
                subtitle: "Stell ein, wie viele Stunden du typischerweise am Handy hängst."
            )
        }
    }

    // MARK: - 2 Years hero

    private var yearsHeroPage: some View {
        VStack(spacing: 16) {
            StoryStage(height: 300) {
                ZStack {
                    TimelineView(.animation(minimumInterval: 1 / 30)) { context in
                        let t = context.date.timeIntervalSinceReferenceDate
                        ForEach(0..<8, id: \.self) { i in
                            Capsule()
                                .fill(TimepayTheme.accentCyan.opacity(0.35))
                                .frame(width: 6, height: 18)
                                .offset(y: -95)
                                .rotationEffect(.degrees(Double(i) * 45 + t * 18))
                        }
                    }

                    VStack(spacing: 6) {
                        Text(String(format: "%.1f", displayedYears))
                            .font(.system(size: 72, weight: .bold, design: .rounded).monospacedDigit())
                            .foregroundStyle(.white)
                            .contentTransition(.numericText())
                            .shadow(color: TimepayTheme.accentCyan.opacity(0.55), radius: 20)
                            .scaleEffect(page == 2 ? 1 : 0.9)
                            .rotation3DEffect(
                                .degrees((hoursPerDay - 3) * 4),
                                axis: (x: 0.15, y: 1, z: 0),
                                perspective: 0.55
                            )

                        Text("JAHRE")
                            .font(.system(size: 16, weight: .bold, design: .rounded))
                            .tracking(4)
                            .foregroundStyle(TimepayTheme.accentCyan)

                        Text("am Handy · bei \(hoursLabel)/Tag · 80 Lebensjahre")
                            .font(.system(size: 12, weight: .medium, design: .rounded))
                            .foregroundStyle(TimepayTheme.textSecondary)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 16)
                    }
                }
            }

            StoryHeadline(
                title: "Das sind Lebensjahre",
                subtitle: "Nicht „ein bisschen Scrollen“ — ein ganzer Abschnitt deines Lebens."
            )
        }
    }

    // MARK: - 3 Life bar / decades

    private var lifeBarPage: some View {
        VStack(spacing: 16) {
            StoryStage(height: 300) {
                VStack(alignment: .leading, spacing: 16) {
                    HStack {
                        Text("80 Jahre Leben")
                            .font(.system(size: 13, weight: .semibold, design: .rounded))
                            .foregroundStyle(TimepayTheme.textSecondary)
                        Spacer()
                        Text(String(format: "%.1f J. Screen", displayedYears))
                            .font(.system(size: 13, weight: .bold, design: .rounded).monospacedDigit())
                            .foregroundStyle(TimepayTheme.accentCyan)
                            .contentTransition(.numericText())
                    }
                    .padding(.horizontal, 4)

                    // 8 decades of an 80-year life; cyan = screen years stacked from age 0.
                    HStack(spacing: 6) {
                        ForEach(0..<8, id: \.self) { decade in
                            let decadeStart = Double(decade * 10)
                            let screen = Double(lifeFill) * lifetimeYears
                            let overlap = max(0, min(screen, decadeStart + 10) - decadeStart)
                            let filled = CGFloat(overlap / 10.0)
                            VStack(spacing: 6) {
                                ZStack(alignment: .bottom) {
                                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                                        .fill(Color.white.opacity(0.08))
                                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                                        .fill(
                                            LinearGradient(
                                                colors: [TimepayTheme.accentCyan, TimepayTheme.accentBlue],
                                                startPoint: .bottom,
                                                endPoint: .top
                                            )
                                        )
                                        .frame(height: 140 * filled)
                                }
                                .frame(height: 140)
                                .overlay {
                                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                                        .strokeBorder(Color.white.opacity(0.14), lineWidth: 1)
                                }
                                .rotation3DEffect(.degrees(filled > 0.05 ? -6 : 0), axis: (x: 1, y: 0, z: 0), perspective: 0.7)

                                Text("\(decade * 10)")
                                    .font(.system(size: 10, weight: .medium, design: .rounded))
                                    .foregroundStyle(TimepayTheme.textSecondary)
                            }
                            .frame(maxWidth: .infinity)
                        }
                    }

                    Text("Cyan = Handy-Jahre in einem 80-Jahre-Leben")
                        .font(.system(size: 12, weight: .medium, design: .rounded))
                        .foregroundStyle(TimepayTheme.textSecondary)
                }
                .padding(.horizontal, 14)
            }

            StoryHeadline(
                title: "Auf 80 Jahre verteilt",
                subtitle: "Jeder Balken ist ein Jahrzehnt. So viel davon gehört dem Handy."
            )
        }
    }

    // MARK: - 4 Compare

    private var comparePage: some View {
        VStack(spacing: 16) {
            StoryStage(height: 300) {
                VStack(spacing: 18) {
                    Text(String(format: "%.1f Jahre", displayedYears))
                        .font(.system(size: 44, weight: .bold, design: .rounded).monospacedDigit())
                        .foregroundStyle(.white)
                        .contentTransition(.numericText())
                        .shadow(color: TimepayTheme.accentCyan.opacity(0.4), radius: 14)

                    HStack(spacing: 10) {
                        ForEach([1, 2, 3, 4], id: \.self) { h in
                            Button {
                                PaymentHaptics.medium()
                                withAnimation(.spring(response: 0.38, dampingFraction: 0.78)) {
                                    comparePick = h
                                    hoursPerDay = Double(h)
                                }
                                animateYears(to: Double(h) * 365.0 * 80.0 / 24.0)
                            } label: {
                                VStack(spacing: 6) {
                                    Text("\(h)h")
                                        .font(.system(size: 20, weight: .bold, design: .rounded))
                                    Text(String(format: "%.0f J.", Double(h) * 365.0 * 80.0 / 24.0))
                                        .font(.system(size: 11, weight: .semibold, design: .rounded).monospacedDigit())
                                        .opacity(0.8)
                                }
                                .foregroundStyle(.white)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 14)
                                .background {
                                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                                        .fill(.ultraThinMaterial)
                                        .overlay {
                                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                                .fill(comparePick == h ? TimepayTheme.accentGradient.opacity(0.55) : Color.white.opacity(0.04))
                                        }
                                        .overlay {
                                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                                .strokeBorder(
                                                    comparePick == h ? TimepayTheme.accentCyan.opacity(0.8) : Color.white.opacity(0.12),
                                                    lineWidth: comparePick == h ? 1.4 : 1
                                                )
                                        }
                                }
                                .scaleEffect(comparePick == h ? 1.05 : 1)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 8)
                }
            }

            StoryHeadline(
                title: "Jede Stunde zählt",
                subtitle: "Tippe eine Option. Der Unterschied ist brutal — in ganzen Jahren."
            )
        }
    }

    // MARK: - 5 Solution

    private var solutionPage: some View {
        VStack(spacing: 16) {
            StoryStage(height: 300) {
                ZStack {
                    // Glass wallet card
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .fill(.ultraThinMaterial)
                        .frame(width: 250, height: 158)
                        .overlay {
                            RoundedRectangle(cornerRadius: 22, style: .continuous)
                                .fill(
                                    LinearGradient(
                                        colors: [
                                            Color.white.opacity(0.14),
                                            TimepayTheme.accentBlue.opacity(0.25),
                                            Color.black.opacity(0.2)
                                        ],
                                        startPoint: .topLeading,
                                        endPoint: .bottomTrailing
                                    )
                                )
                        }
                        .overlay {
                            RoundedRectangle(cornerRadius: 22, style: .continuous)
                                .strokeBorder(TimepayTheme.glassStrokeGradient, lineWidth: 1.3)
                        }
                        .rotation3DEffect(
                            .degrees(cardTilt ? 16 : -12),
                            axis: (x: 0.35, y: 1, z: 0.05),
                            perspective: 0.55
                        )
                        .shadow(color: TimepayTheme.accentBlue.opacity(0.4), radius: 28, y: 14)

                    VStack(spacing: 8) {
                        Text("TIMEPAY")
                            .font(.system(size: 12, weight: .bold, design: .rounded))
                            .tracking(2.5)
                            .foregroundStyle(.white.opacity(0.65))
                        Text("Bezahle Minuten.\nBehalte Jahre.")
                            .font(.system(size: 22, weight: .bold, design: .rounded))
                            .foregroundStyle(.white)
                            .multilineTextAlignment(.center)

                        Button {
                            guard !paid else { return }
                            PaymentHaptics.rigid()
                            withAnimation(.spring(response: 0.5, dampingFraction: 0.7)) { paid = true }
                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) { PaymentHaptics.success() }
                        } label: {
                            HStack(spacing: 8) {
                                Image(systemName: paid ? "checkmark.circle.fill" : "lock.fill")
                                Text(paid ? "Bewusst freigeschaltet" : "Tippen = Entscheidung")
                                    .font(.system(size: 13, weight: .bold, design: .rounded))
                            }
                            .foregroundStyle(paid ? TimepayTheme.success : .white)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 10)
                            .background(.ultraThinMaterial, in: Capsule())
                            .overlay(Capsule().strokeBorder(Color.white.opacity(0.2), lineWidth: 1))
                        }
                        .buttonStyle(.plain)
                        .scaleEffect(paid ? 1.04 : 1)
                    }
                    .rotation3DEffect(
                        .degrees(cardTilt ? 16 : -12),
                        axis: (x: 0.35, y: 1, z: 0.05),
                        perspective: 0.55
                    )
                }
            }

            StoryHeadline(
                title: "Darum TIMEPAY",
                subtitle: "Ein Wallet für Bildschirmzeit: zahlen, entsperren, bewusst bleiben."
            )
        }
    }

    // MARK: - Helpers

    private var hoursLabel: String {
        hoursPerDay == hoursPerDay.rounded()
            ? "\(Int(hoursPerDay)) Std"
            : String(format: "%.1f Std", hoursPerDay)
    }

    private func stepButton(_ system: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: system)
                .font(.system(size: 16, weight: .bold))
                .foregroundStyle(.white)
                .frame(width: 44, height: 44)
                .background(.ultraThinMaterial, in: Circle())
                .overlay(Circle().strokeBorder(Color.white.opacity(0.2), lineWidth: 1))
        }
        .buttonStyle(.plain)
    }

    private func animateYears(to target: Double) {
        let start = displayedYears
        let steps = 18
        for i in 1...steps {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.028 * Double(i)) {
                withAnimation(.easeOut(duration: 0.08)) {
                    displayedYears = start + (target - start) * (Double(i) / Double(steps))
                }
            }
        }
    }
}
