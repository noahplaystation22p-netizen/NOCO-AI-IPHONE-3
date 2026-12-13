import SwiftUI

/// „Wie kann ich Minuten verdienen?“ — Quests, Gehalt, Freeze, Streak (ohne Girocard-Dauerfeuer).
struct OnboardingEarnMinutesView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var page = 0

    var body: some View {
        OnboardingChrome(
            pageCount: 5,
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
                    case 3: sceneStreak
                    default: sceneFinale
                    }
                }
                Spacer(minLength: 2)
            }
        }
        .onChange(of: page) { _, _ in PaymentHaptics.soft() }
    }

    private var sceneQuests: some View {
        VStack(spacing: 14) {
            headerBlock(
                title: "Wie kann ich Minuten verdienen?",
                subtitle: "Mehrere Wege, dein TIMEPAY-Wallet aufzufüllen."
            )
            StoryStage(height: 180) {
                EarnDemo.QuestCheck()
            }
            StoryHeadline(
                title: "Durch Quests",
                subtitle: "Erledige deine persönlichen Quests und erhalte dafür TIMEPAY-Minuten. Lernen, Beten, Sport — du bestimmst Ziele und Belohnungen."
            )
        }
    }

    private var sceneSalary: some View {
        VStack(spacing: 14) {
            StoryStage(height: 180) {
                EarnDemo.SalaryPulse()
            }
            StoryHeadline(
                title: "Durch dein Monatsgehalt",
                subtitle: "Lege dein TIMEPAY-Gehalt fest. Die Minuten werden nach deinem Zeitplan gutgeschrieben."
            )
        }
    }

    private var sceneFreeze: some View {
        VStack(spacing: 14) {
            StoryStage(height: 180) {
                EarnDemo.FreezeSpark()
            }
            StoryHeadline(
                title: "Durch Konto einfrieren",
                subtitle: "Friere dein Konto ein und verzichte auf Auszahlungen. Belohnung: 5 % der Zeit (abgerundet) — erst ab einer vollen Bonus-Minute, maximal 10."
            )
        }
    }

    private var sceneStreak: some View {
        VStack(spacing: 14) {
            StoryStage(height: 190) {
                EarnDemo.StreakFlame()
            }
            StoryHeadline(
                title: "Durch deinen Streak",
                subtitle: "Alle Pflicht-Quests erledigt und Tageslimit eingehalten? Die Flamme wächst — Tag 1 = +1 Min, Tag 2 = +2 … maximal +10 Min am Stück."
            )
        }
    }

    private var sceneFinale: some View {
        VStack(spacing: 14) {
            StoryStage(height: 200) {
                EarnDemo.FourSourcesFinale()
            }
            StoryHeadline(
                title: "Vier Wege. Ein Wallet. Deine Zeit.",
                subtitle: "Du entscheidest, wie du Minuten verdienst und einsetzt."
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

// MARK: - Lightweight demos (no VirtualTimeCard)

private enum EarnDemo {
    struct QuestCheck: View {
        @State private var done = false
        var body: some View {
            HStack(spacing: 12) {
                Image(systemName: done ? "checkmark.circle.fill" : "checklist")
                    .font(.system(size: 28, weight: .semibold))
                    .foregroundStyle(done ? TimepayTheme.success : TimepayTheme.accentCyan)
                VStack(alignment: .leading, spacing: 4) {
                    Text("Tages-Quest")
                        .font(.system(size: 16, weight: .semibold, design: .rounded))
                        .foregroundStyle(.white)
                    Text(done ? "+15 Min gutgeschrieben" : "Offen · +15 Min")
                        .font(.system(size: 13, weight: .medium, design: .rounded))
                        .foregroundStyle(done ? TimepayTheme.success : TimepayTheme.textSecondary)
                }
                Spacer()
            }
            .padding(18)
            .background(Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .onAppear {
                done = false
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.7) {
                    withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) { done = true }
                    PaymentHaptics.success()
                }
            }
        }
    }

    struct SalaryPulse: View {
        @State private var show = false
        var body: some View {
            VStack(spacing: 10) {
                Text("GEHALT")
                    .font(.system(size: 11, weight: .bold, design: .rounded))
                    .tracking(1.4)
                    .foregroundStyle(TimepayTheme.accentCyan)
                Text(show ? "+60 Min" : "…")
                    .font(.system(size: 36, weight: .heavy, design: .rounded))
                    .foregroundStyle(.white)
                    .contentTransition(.numericText())
                Text("Automatisch nach Plan")
                    .font(.system(size: 13, weight: .medium, design: .rounded))
                    .foregroundStyle(TimepayTheme.textSecondary)
            }
            .padding(22)
            .frame(maxWidth: .infinity)
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            .onAppear {
                show = false
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) {
                    withAnimation { show = true }
                    PaymentHaptics.medium()
                }
            }
        }
    }

    struct FreezeSpark: View {
        @State private var thawed = false
        var body: some View {
            VStack(spacing: 12) {
                Image(systemName: thawed ? "sun.max.fill" : "snowflake")
                    .font(.system(size: 44, weight: .semibold))
                    .foregroundStyle(thawed ? TimepayTheme.accentCyan : TimepayTheme.accentBlueSoft)
                    .symbolEffect(.pulse, isActive: !thawed)
                Text(thawed ? "+3 Min Freeze Bonus" : "Konto eingefroren …")
                    .font(.system(size: 15, weight: .semibold, design: .rounded))
                    .foregroundStyle(thawed ? TimepayTheme.success : TimepayTheme.textSecondary)
            }
            .onAppear {
                thawed = false
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.9) {
                    withAnimation(.spring(response: 0.45, dampingFraction: 0.8)) { thawed = true }
                    PaymentHaptics.success()
                }
            }
        }
    }

    struct StreakFlame: View {
        @State private var day = 1
        var body: some View {
            VStack(spacing: 12) {
                Image(systemName: "flame.fill")
                    .font(.system(size: 48, weight: .bold))
                    .foregroundStyle(
                        LinearGradient(
                            colors: [Color.orange, Color.red.opacity(0.85)],
                            startPoint: .bottom,
                            endPoint: .top
                        )
                    )
                    .symbolEffect(.pulse, options: .repeating.speed(0.45), isActive: true)
                Text("\(day)‑Tage‑Streak")
                    .font(.system(size: 20, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                    .contentTransition(.numericText())
                Text("+\(min(10, day)) Min Bonus")
                    .font(.system(size: 14, weight: .semibold, design: .rounded))
                    .foregroundStyle(TimepayTheme.accentCyan)
            }
            .onAppear {
                day = 1
                for i in 2...5 {
                    DispatchQueue.main.asyncAfter(deadline: .now() + Double(i - 1) * 0.35) {
                        withAnimation { day = i }
                        PaymentHaptics.soft()
                    }
                }
            }
        }
    }

    struct FourSourcesFinale: View {
        @State private var step = 0
        private let items: [(String, String)] = [
            ("checklist", "Quests"),
            ("banknote", "Gehalt"),
            ("snowflake", "Freeze"),
            ("flame.fill", "Streak")
        ]

        var body: some View {
            VStack(spacing: 14) {
                HStack(spacing: 8) {
                    ForEach(Array(items.enumerated()), id: \.offset) { i, item in
                        VStack(spacing: 6) {
                            Image(systemName: item.0)
                                .font(.system(size: 18, weight: .semibold))
                                .foregroundStyle(i == 3 ? Color.orange : TimepayTheme.accentCyan)
                                .frame(width: 40, height: 40)
                                .background(Color.white.opacity(0.1), in: Circle())
                            Text(item.1)
                                .font(.system(size: 10, weight: .semibold, design: .rounded))
                                .foregroundStyle(.white)
                        }
                        .opacity(step > i ? 1 : 0.25)
                        .scaleEffect(step > i ? 1 : 0.9)
                    }
                }
                Text("→ Wallet")
                    .font(.system(size: 14, weight: .bold, design: .rounded))
                    .foregroundStyle(TimepayTheme.accentCyan)
                    .opacity(step >= 4 ? 1 : 0.3)
            }
            .onAppear {
                step = 0
                for i in 1...4 {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.4 * Double(i)) {
                        withAnimation(.spring(response: 0.4, dampingFraction: 0.84)) { step = i }
                        if i == 4 { PaymentHaptics.success() } else { PaymentHaptics.soft() }
                    }
                }
            }
        }
    }
}
