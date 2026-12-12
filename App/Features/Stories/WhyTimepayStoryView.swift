import SwiftUI

/// „Warum TIMEPAY?“ — Lebenszeit visualisieren, 5 swipebare Screens.
struct WhyTimepayStoryView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var page = 0
    @State private var hoursPerDay: Double = 2.0
    @State private var paid = false
    @State private var drop = false
    @State private var gridFill = false

    private var lifetimeYears: Double {
        hoursPerDay * 365.0 * 80.0 / 24.0
    }

    var body: some View {
        StoryChrome(pageCount: 5, page: $page, onClose: { dismiss() }) { index in
            VStack(spacing: 22) {
                Spacer(minLength: 4)
                Group {
                    switch index {
                    case 0: hookPage
                    case 1: sliderPage
                    case 2: gridPage
                    case 3: frictionPage
                    default: punchlinePage
                    }
                }
                Spacer(minLength: 4)
            }
        }
        .onChange(of: page) { _, new in
            if new == 2 {
                gridFill = false
                withAnimation(.easeOut(duration: 1.2).delay(0.15)) { gridFill = true }
            }
            if new == 0 {
                drop = false
                withAnimation(.easeInOut(duration: 1.4).repeatForever(autoreverses: true)) { drop = true }
            }
        }
        .onAppear {
            withAnimation(.easeInOut(duration: 1.4).repeatForever(autoreverses: true)) { drop = true }
        }
    }

    // MARK: - Pages

    private var hookPage: some View {
        VStack(spacing: 20) {
            StoryStage {
                ZStack {
                    StoryPhone3D()
                    ForEach(0..<5, id: \.self) { i in
                        Text("−1 Min")
                            .font(.system(size: 12, weight: .bold, design: .rounded))
                            .foregroundStyle(TimepayTheme.danger.opacity(0.9))
                            .offset(
                                x: CGFloat([-48, -20, 10, 36, 55][i]),
                                y: drop ? CGFloat([-40, -10, 20, 50, 80][i]) : CGFloat([-90, -70, -50, -30, -10][i])
                            )
                            .opacity(drop ? 0.15 : 0.95)
                            .rotation3DEffect(.degrees(Double(i) * 8 - 16), axis: (x: 0, y: 1, z: 0))
                    }
                }
            }
            StoryHeadline(
                title: "Dein Handy kostet Lebenszeit",
                subtitle: "Jede Minute Scrollen ist eine Minute, die du nicht zurückbekommst."
            )
        }
    }

    private var sliderPage: some View {
        VStack(spacing: 18) {
            StoryStage {
                VStack(spacing: 8) {
                    Text(String(format: "%.1f", lifetimeYears))
                        .font(.system(size: 64, weight: .bold, design: .rounded).monospacedDigit())
                        .foregroundStyle(.white)
                        .contentTransition(.numericText())
                        .shadow(color: TimepayTheme.accentCyan.opacity(0.35), radius: 16)
                    Text("Jahre am Handy")
                        .font(.system(size: 15, weight: .semibold, design: .rounded))
                        .foregroundStyle(TimepayTheme.accentCyan)
                    Text("bei \(hoursLabel)/Tag · über 80 Jahre")
                        .font(.system(size: 13, weight: .medium, design: .rounded))
                        .foregroundStyle(TimepayTheme.textSecondary)
                }
                .rotation3DEffect(.degrees((hoursPerDay - 2.5) * 6), axis: (x: 0.1, y: 1, z: 0), perspective: 0.7)
            }

            StoryHeadline(
                title: "Was kostet dein Tag?",
                subtitle: "Zieh den Regler. Kleine Stunden werden zu ganzen Lebensjahren."
            )

            VStack(spacing: 8) {
                Slider(value: $hoursPerDay, in: 1...4, step: 0.5)
                    .tint(TimepayTheme.accentCyan)
                    .onChange(of: hoursPerDay) { _, _ in PaymentHaptics.soft() }
                HStack {
                    Text("1 Std")
                    Spacer()
                    Text("4 Std")
                }
                .font(.system(size: 12, weight: .medium, design: .rounded))
                .foregroundStyle(TimepayTheme.textSecondary)
            }
            .padding(.horizontal, 8)
            .accessibilityLabel("Stunden Bildschirmzeit pro Tag")
        }
    }

    private var gridPage: some View {
        VStack(spacing: 18) {
            StoryStage {
                let cols = 16
                let rows = 5
                let total = cols * rows
                let filled = Int((lifetimeYears / 24.0) * Double(total)).clamped(to: 4...total)

                VStack(spacing: 10) {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: cols), spacing: 4) {
                        ForEach(0..<total, id: \.self) { i in
                            RoundedRectangle(cornerRadius: 2, style: .continuous)
                                .fill(i < (gridFill ? filled : 0) ? TimepayTheme.accentCyan.opacity(0.85) : Color.white.opacity(0.12))
                                .frame(height: 10)
                                .scaleEffect(i < (gridFill ? filled : 0) ? 1 : 0.85)
                        }
                    }
                    .padding(.horizontal, 16)

                    Text("Jeder Block ≈ ein Lebensmonat")
                        .font(.system(size: 12, weight: .medium, design: .rounded))
                        .foregroundStyle(TimepayTheme.textSecondary)
                }
            }

            StoryHeadline(
                title: "So sieht es aus",
                subtitle: "1–2 Stunden am Tag wirken harmlos — über ein Leben summieren sie sich zu Jahren."
            )
        }
    }

    private var frictionPage: some View {
        VStack(spacing: 18) {
            StoryStage {
                ZStack {
                    Circle()
                        .fill(TimepayTheme.accentBlue.opacity(0.2))
                        .frame(width: 160, height: 160)
                        .blur(radius: 20)
                        .scaleEffect(paid ? 1.3 : 0.9)

                    Circle()
                        .fill(.ultraThinMaterial)
                        .frame(width: 120, height: 120)
                        .overlay {
                            Circle().strokeBorder(TimepayTheme.glassStrokeGradient, lineWidth: 1.4)
                        }
                        .overlay {
                            Image(systemName: paid ? "checkmark" : "lock.fill")
                                .font(.system(size: 40, weight: .bold))
                                .foregroundStyle(paid ? TimepayTheme.success : .white)
                                .contentTransition(.symbolEffect(.replace))
                        }
                        .rotation3DEffect(.degrees(paid ? 360 : 0), axis: (x: 0, y: 1, z: 0), perspective: 0.6)
                        .scaleEffect(paid ? 1.08 : 1)
                        .shadow(color: (paid ? TimepayTheme.success : TimepayTheme.accentBlue).opacity(0.45), radius: 18)

                    if !paid {
                        Text("Tippen zum Freischalten")
                            .font(.system(size: 12, weight: .semibold, design: .rounded))
                            .foregroundStyle(.white.opacity(0.55))
                            .offset(y: 88)
                    }
                }
                .onTapGesture {
                    guard !paid else { return }
                    PaymentHaptics.rigid()
                    withAnimation(.spring(response: 0.55, dampingFraction: 0.72)) {
                        paid = true
                    }
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
                        PaymentHaptics.success()
                    }
                }
            }

            StoryHeadline(
                title: "Friction ist das Feature",
                subtitle: "Statt endlos scrollen: bewusst bezahlen. Eine Geste. Eine Entscheidung. Dann Minuten."
            )
        }
    }

    private var punchlinePage: some View {
        VStack(spacing: 18) {
            StoryStage {
                ZStack {
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [
                                    Color(red: 0.10, green: 0.18, blue: 0.36),
                                    Color(red: 0.04, green: 0.07, blue: 0.14)
                                ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .frame(width: 240, height: 148)
                        .overlay {
                            RoundedRectangle(cornerRadius: 20, style: .continuous)
                                .strokeBorder(TimepayTheme.glassStrokeGradient, lineWidth: 1.2)
                        }
                        .rotation3DEffect(.degrees(14), axis: (x: 0.4, y: 1, z: 0), perspective: 0.65)
                        .shadow(color: TimepayTheme.accentBlue.opacity(0.35), radius: 20, y: 10)

                    VStack(spacing: 6) {
                        Text("TIMEPAY")
                            .font(.system(size: 13, weight: .bold, design: .rounded))
                            .tracking(2)
                            .foregroundStyle(.white.opacity(0.7))
                        Text("Wallet für\nBildschirmzeit")
                            .font(.system(size: 22, weight: .bold, design: .rounded))
                            .foregroundStyle(.white)
                            .multilineTextAlignment(.center)
                    }
                    .rotation3DEffect(.degrees(14), axis: (x: 0.4, y: 1, z: 0), perspective: 0.65)
                }
            }

            StoryHeadline(
                title: "Darum gibt es TIMEPAY",
                subtitle: "Ein Zeitkonto. Klare Minuten. Weniger Drift — mehr Kontrolle über dein Leben."
            )
        }
    }

    private var hoursLabel: String {
        if hoursPerDay == hoursPerDay.rounded() {
            return "\(Int(hoursPerDay)) Std"
        }
        return String(format: "%.1f Std", hoursPerDay)
    }
}

private extension Int {
    func clamped(to range: ClosedRange<Int>) -> Int {
        Swift.min(Swift.max(self, range.lowerBound), range.upperBound)
    }
}
