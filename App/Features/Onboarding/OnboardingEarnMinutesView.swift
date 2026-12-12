import SwiftUI

/// „Wie kann ich Minuten verdienen?“ — Quests, Gehalt, Freeze Bonus.
struct OnboardingEarnMinutesView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var page = 0

    var body: some View {
        OnboardingChrome(
            pageCount: 4,
            page: $page,
            finishTitle: "Verstanden",
            onClose: { dismiss() },
            onFinished: { OnboardingProgress.earnDone = true }
        ) { index in
            VStack(spacing: 16) {
                Spacer(minLength: 2)
                Group {
                    switch index {
                    case 0: sceneQuests
                    case 1: sceneSalary
                    case 2: sceneFreeze
                    default: sceneFinale
                    }
                }
                Spacer(minLength: 2)
            }
        }
        .onChange(of: page) { _, _ in
            PaymentHaptics.soft()
        }
    }

    // MARK: - Scene 1 Quests

    private var sceneQuests: some View {
        VStack(spacing: 14) {
            headerBlock(
                title: "Wie kann ich Minuten verdienen?",
                subtitle: "Es gibt drei Möglichkeiten, dein TIMEPAY-Wallet aufzufüllen."
            )
            StoryStage(height: 200) {
                EarnDemo.QuestToWallet()
            }
            StoryHeadline(
                title: "Durch Quests",
                subtitle: "Erledige deine persönlichen Quests und erhalte dafür TIMEPAY-Minuten. Ob Lernen, Beten, Sport oder andere tägliche Aufgaben – du bestimmst deine Ziele und Belohnungen."
            )
        }
    }

    // MARK: - Scene 2 Salary

    private var sceneSalary: some View {
        VStack(spacing: 14) {
            StoryStage(height: 210) {
                EarnDemo.SalaryToWallet()
            }
            StoryHeadline(
                title: "Durch dein Monatsgehalt",
                subtitle: "Lege dein persönliches TIMEPAY-Monatsgehalt fest. Deine geplanten Minuten werden nach deinem eingestellten Zeitplan deinem Wallet gutgeschrieben."
            )
        }
    }

    // MARK: - Scene 3 Freeze

    private var sceneFreeze: some View {
        VStack(spacing: 14) {
            StoryStage(height: 220) {
                EarnDemo.FreezeBonusToWallet()
            }
            StoryHeadline(
                title: "Durch Konto einfrieren",
                subtitle: "Friere dein Konto für eine bestimmte Zeit ein und verzichte währenddessen auf Auszahlungen. Als Belohnung erhältst du 5 % der abgeschlossenen Einfrierzeit – mindestens 1 und maximal 10 Minuten."
            )
        }
    }

    // MARK: - Finale

    private var sceneFinale: some View {
        VStack(spacing: 14) {
            StoryStage(height: 220) {
                EarnDemo.ThreeSourcesFinale()
            }
            StoryHeadline(
                title: "Drei Wege. Ein Wallet. Deine Zeit.",
                subtitle: "Du entscheidest, wie du deine Minuten verdienst und einsetzt."
            )
        }
    }

    private func headerBlock(title: String, subtitle: String) -> some View {
        VStack(spacing: 8) {
            Text(title)
                .font(.system(size: 22, weight: .bold, design: .rounded))
                .foregroundStyle(.white)
                .multilineTextAlignment(.center)
            Text(subtitle)
                .font(.system(size: 13, weight: .medium, design: .rounded))
                .foregroundStyle(TimepayTheme.textSecondary)
                .multilineTextAlignment(.center)
        }
    }
}

// MARK: - Earn demos

private enum EarnDemo {
    struct QuestToWallet: View {
        @Environment(\.accessibilityReduceMotion) private var reduceMotion
        @State private var done = false
        @State private var fly = false
        @State private var balance = 40

        var body: some View {
            VStack(spacing: 12) {
                HStack(spacing: 12) {
                    Image(systemName: done ? "checkmark.circle.fill" : "book.fill")
                        .foregroundStyle(done ? TimepayTheme.success : TimepayTheme.accentCyan)
                        .font(.system(size: 22, weight: .semibold))
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Bibel lesen")
                            .font(.system(size: 15, weight: .semibold, design: .rounded))
                            .foregroundStyle(.white)
                        Text(done ? "Erledigt" : "Quest · +15 Min")
                            .font(.system(size: 12, weight: .medium, design: .rounded))
                            .foregroundStyle(done ? TimepayTheme.success : TimepayTheme.textSecondary)
                    }
                    Spacer()
                }
                .padding(14)
                .background(Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 16, style: .continuous))

                ZStack {
                    OnboardingDemo.CardBalance(balance: balance, maxHeight: 88)
                    if fly {
                        Text("+15 Min")
                            .font(.system(size: 13, weight: .bold, design: .rounded))
                            .foregroundStyle(TimepayTheme.success)
                            .offset(y: reduceMotion ? 0 : -28)
                            .transition(.opacity.combined(with: .scale))
                    }
                }
            }
            .onAppear { run() }
        }

        private func run() {
            done = false
            fly = false
            balance = 40
            let d = reduceMotion ? 0.3 : 0.75
            DispatchQueue.main.asyncAfter(deadline: .now() + d) {
                withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) { done = true }
                PaymentHaptics.success()
                DispatchQueue.main.asyncAfter(deadline: .now() + d * 0.7) {
                    withAnimation {
                        fly = true
                        balance = 55
                    }
                }
            }
        }
    }

    struct SalaryToWallet: View {
        @Environment(\.accessibilityReduceMotion) private var reduceMotion
        @State private var showPay = false
        @State private var balance = 80

        var body: some View {
            VStack(spacing: 12) {
                if showPay {
                    VStack(spacing: 6) {
                        Text("GEHALT")
                            .font(.system(size: 11, weight: .bold, design: .rounded))
                            .tracking(1.2)
                            .foregroundStyle(TimepayTheme.accentCyan)
                        Text("+60 Min")
                            .font(.system(size: 28, weight: .heavy, design: .rounded))
                            .foregroundStyle(.white)
                        Text("Monatsgehalt gutgeschrieben")
                            .font(.system(size: 12, weight: .medium, design: .rounded))
                            .foregroundStyle(TimepayTheme.textSecondary)
                    }
                    .padding(16)
                    .frame(maxWidth: .infinity)
                    .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .overlay {
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .strokeBorder(TimepayTheme.accentCyan.opacity(0.35), lineWidth: 1)
                    }
                    .transition(.move(edge: .top).combined(with: .opacity))
                }

                OnboardingDemo.CardBalance(balance: balance, maxHeight: 96)
            }
            .onAppear { run() }
        }

        private func run() {
            showPay = false
            balance = 80
            let d = reduceMotion ? 0.25 : 0.65
            DispatchQueue.main.asyncAfter(deadline: .now() + d) {
                withAnimation(.spring(response: 0.45, dampingFraction: 0.82)) { showPay = true }
                PaymentHaptics.medium()
                DispatchQueue.main.asyncAfter(deadline: .now() + d) {
                    withAnimation(.easeOut(duration: 0.7)) { balance = 140 }
                    PaymentHaptics.success()
                }
            }
        }
    }

    struct FreezeBonusToWallet: View {
        @Environment(\.accessibilityReduceMotion) private var reduceMotion
        @State private var frozen = true
        @State private var ice = 1.0
        @State private var bonusShown = false
        @State private var balance = 90
        @State private var elapsed = "00:58:12"

        var body: some View {
            VStack(spacing: 10) {
                ZStack {
                    OnboardingDemo.CardBalance(balance: balance, maxHeight: 100)
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .fill(Color.cyan.opacity(0.14 * ice))
                        .overlay {
                            VStack(spacing: 4) {
                                Image(systemName: "snowflake")
                                    .font(.system(size: 22, weight: .semibold))
                                    .foregroundStyle(TimepayTheme.accentCyan.opacity(ice))
                                Text(elapsed)
                                    .font(.system(size: 16, weight: .bold, design: .rounded).monospacedDigit())
                                    .foregroundStyle(.white.opacity(ice))
                            }
                        }
                        .padding(.horizontal, 28)
                        .opacity(ice)
                        .allowsHitTesting(false)

                    if bonusShown {
                        Text("+3 Min")
                            .font(.system(size: 14, weight: .heavy, design: .rounded))
                            .foregroundStyle(TimepayTheme.accentCyan)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(.ultraThinMaterial, in: Capsule())
                            .offset(y: reduceMotion ? 0 : -36)
                            .transition(.opacity.combined(with: .scale))
                    }
                }
            }
            .onAppear { run() }
        }

        private func run() {
            frozen = true
            ice = 1
            bonusShown = false
            balance = 90
            elapsed = "00:58:12"
            let melt = reduceMotion ? 0.3 : 1.0
            DispatchQueue.main.asyncAfter(deadline: .now() + (reduceMotion ? 0.2 : 0.55)) {
                withAnimation(.easeInOut(duration: melt)) { ice = 0 }
                DispatchQueue.main.asyncAfter(deadline: .now() + melt * 0.7) {
                    withAnimation {
                        bonusShown = true
                        balance = 93
                        frozen = false
                    }
                    PaymentHaptics.success()
                }
            }
        }
    }

    struct ThreeSourcesFinale: View {
        @Environment(\.accessibilityReduceMotion) private var reduceMotion
        @State private var step = 0

        private let items: [(String, String)] = [
            ("checklist", "Quests"),
            ("banknote", "Monatsgehalt"),
            ("snowflake", "Konto einfrieren")
        ]

        var body: some View {
            VStack(spacing: 16) {
                HStack(spacing: 10) {
                    ForEach(Array(items.enumerated()), id: \.offset) { i, item in
                        VStack(spacing: 8) {
                            Image(systemName: item.0)
                                .font(.system(size: 20, weight: .semibold))
                                .foregroundStyle(TimepayTheme.accentCyan)
                                .frame(width: 44, height: 44)
                                .background(Color.white.opacity(0.1), in: Circle())
                            Text(item.1)
                                .font(.system(size: 11, weight: .semibold, design: .rounded))
                                .foregroundStyle(.white)
                                .lineLimit(1)
                                .minimumScaleFactor(0.8)
                        }
                        .opacity(step > i ? 1 : 0.25)
                        .scaleEffect(step > i ? 1 : 0.9)
                        .offset(y: step >= 4 ? 28 : 0)
                    }
                }

                Image(systemName: "arrow.down")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(TimepayTheme.accentCyan.opacity(step >= 4 ? 1 : 0.25))

                OnboardingDemo.CardBalance(balance: step >= 4 ? 160 : 100, maxHeight: 92)
                    .scaleEffect(step >= 4 ? 1.04 : 1)
            }
            .onAppear { run() }
        }

        private func run() {
            step = 0
            let d = reduceMotion ? 0.2 : 0.45
            for i in 1...4 {
                DispatchQueue.main.asyncAfter(deadline: .now() + d * Double(i)) {
                    withAnimation(.spring(response: 0.42, dampingFraction: 0.84)) { step = i }
                    if i == 4 { PaymentHaptics.success() }
                    else { PaymentHaptics.soft() }
                }
            }
        }
    }
}
