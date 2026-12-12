import SwiftUI

/// „Wozu ist TIMEPAY?“ — Sinn hinter der App.
struct OnboardingWhyView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var page = 0
    @State private var clockTick = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        OnboardingChrome(
            pageCount: 5,
            page: $page,
            finishTitle: "Verstanden",
            onClose: { dismiss() },
            onFinished: { OnboardingProgress.whyDone = true }
        ) { index in
            VStack(spacing: 18) {
                Spacer(minLength: 4)
                Group {
                    switch index {
                    case 0: sceneProblem
                    case 1: sceneChoice
                    case 2: sceneRules
                    case 3: sceneSpace
                    default: sceneClose
                    }
                }
                Spacer(minLength: 4)
            }
        }
        .onChange(of: page) { _, new in
            if new == 0 {
                clockTick = false
                withAnimation(reduceMotion ? .default : .easeInOut(duration: 1.2).repeatForever(autoreverses: true)) {
                    clockTick = true
                }
            }
        }
    }

    private var sceneProblem: some View {
        VStack(spacing: 18) {
            StoryStage(height: 260) {
                ZStack {
                    StoryPhone3D(accent: TimepayTheme.accentBlue)
                        .scaleEffect(0.85)
                    Image(systemName: "clock")
                        .font(.system(size: 36, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.9))
                        .rotationEffect(.degrees(clockTick ? 18 : -12))
                        .offset(x: 70, y: -80)
                }
            }
            StoryHeadline(
                title: "Manchmal vergeht mehr Zeit",
                subtitle: "…am Bildschirm, als man eigentlich wollte."
            )
        }
    }

    private var sceneChoice: some View {
        VStack(spacing: 18) {
            StoryStage(height: 260) {
                OnboardingDemo.CardBalance(balance: 90)
                    .padding(.horizontal, 12)
            }
            StoryHeadline(
                title: "Die bewusste Entscheidung",
                subtitle: "TIMEPAY hilft dir, deine Bildschirmzeit bewusst zu verwalten."
            )
        }
    }

    private var sceneRules: some View {
        VStack(spacing: 18) {
            StoryStage(height: 280) {
                VStack(spacing: 10) {
                    ruleChip("Tageslimit", "gauge.with.needle")
                    ruleChip("Wallet einfrieren", "snowflake")
                    ruleChip("Sperrzeiten · Cooling · Cooldown", "timer")
                    ruleChip("Globaler Änderungsschutz", "lock.shield")
                }
                .padding(.horizontal, 16)
            }
            StoryHeadline(
                title: "Eigene Regeln",
                subtitle: "Limit, Freeze, Zeitplan und Schutz — so wie du sie brauchst."
            )
        }
    }

    private var sceneSpace: some View {
        VStack(spacing: 18) {
            StoryStage(height: 260) {
                HStack(spacing: 28) {
                    calmIcon("book.fill")
                    calmIcon("figure.walk")
                    calmIcon("cup.and.saucer.fill")
                }
            }
            StoryHeadline(
                title: "Zeit für anderes",
                subtitle: "Damit mehr Zeit für die Dinge bleibt, die dir wirklich wichtig sind."
            )
        }
    }

    private var sceneClose: some View {
        VStack(spacing: 18) {
            StoryStage(height: 240) {
                VStack(spacing: 12) {
                    Image(systemName: "sparkles")
                        .font(.system(size: 40, weight: .semibold))
                        .foregroundStyle(TimepayTheme.accentCyan)
                    Text("Mehr Kontrolle.\nNicht weniger Leben.")
                        .font(.system(size: 20, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                        .multilineTextAlignment(.center)
                }
            }
            StoryHeadline(
                title: "Dein Tempo",
                subtitle: "Nicht weniger Leben am Bildschirm. Mehr Kontrolle über deine Zeit."
            )
        }
    }

    private func ruleChip(_ title: String, _ icon: String) -> some View {
        HStack(spacing: 10) {
            Image(systemName: icon)
                .foregroundStyle(TimepayTheme.accentCyan)
                .frame(width: 22)
            Text(title)
                .font(.system(size: 14, weight: .semibold, design: .rounded))
                .foregroundStyle(.white)
            Spacer()
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(Color.white.opacity(0.08), in: Capsule())
    }

    private func calmIcon(_ name: String) -> some View {
        Image(systemName: name)
            .font(.system(size: 32, weight: .medium))
            .foregroundStyle(TimepayTheme.accentCyan)
            .frame(width: 64, height: 64)
            .background(Color.white.opacity(0.08), in: Circle())
    }
}
