import SwiftUI

/// „Was ist TIMEPAY?“ — Grundidee in 4 Szenen.
struct OnboardingWhatIsView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var page = 0
    @State private var clockToMinutes = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        OnboardingChrome(
            pageCount: 4,
            page: $page,
            finishTitle: "TIMEPAY entdecken",
            onClose: { dismiss() },
            onFinished: { OnboardingProgress.whatDone = true }
        ) { index in
            VStack(spacing: 18) {
                Spacer(minLength: 4)
                Group {
                    switch index {
                    case 0: sceneIdea
                    case 1: sceneCurrency
                    case 2: scenePay
                    default: scenePrinciple
                    }
                }
                Spacer(minLength: 4)
            }
        }
        .onChange(of: page) { _, new in
            if new == 1 {
                clockToMinutes = false
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) {
                    withAnimation(reduceMotion ? .easeInOut(duration: 0.25) : .spring(response: 0.55, dampingFraction: 0.82)) {
                        clockToMinutes = true
                    }
                }
            }
        }
    }

    private var sceneIdea: some View {
        VStack(spacing: 18) {
            StoryStage(height: 260) {
                VStack(spacing: 14) {
                    Text("TIMEPAY")
                        .font(.system(size: 34, weight: .heavy, design: .rounded))
                        .foregroundStyle(
                            LinearGradient(
                                colors: [.white, TimepayTheme.accentCyan],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                    Text("Deine Zeit. Deine Entscheidung.")
                        .font(.system(size: 15, weight: .medium, design: .rounded))
                        .foregroundStyle(TimepayTheme.textSecondary)
                    OnboardingDemo.CardBalance(balance: 120)
                        .padding(.horizontal, 12)
                }
            }
            StoryHeadline(
                title: "Was ist TIMEPAY?",
                subtitle: "Dein Wallet für bewusste Bildschirmzeit — in Minuten."
            )
        }
    }

    private var sceneCurrency: some View {
        VStack(spacing: 18) {
            StoryStage(height: 260) {
                ZStack {
                    if !clockToMinutes {
                        Image(systemName: "clock.fill")
                            .font(.system(size: 72, weight: .medium))
                            .foregroundStyle(TimepayTheme.accentCyan)
                            .symbolEffect(.pulse, isActive: !reduceMotion)
                    } else {
                        VStack(spacing: 12) {
                            HStack(spacing: 8) {
                                ForEach(0..<5, id: \.self) { i in
                                    Text("1 Min")
                                        .font(.system(size: 11, weight: .bold, design: .rounded))
                                        .foregroundStyle(.white)
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 5)
                                        .background(TimepayTheme.accentCyan.opacity(0.35), in: Capsule())
                                        .offset(y: reduceMotion ? 0 : CGFloat(i % 2 == 0 ? -6 : 6))
                                }
                            }
                            OnboardingDemo.CardBalance(balance: 120)
                                .padding(.horizontal, 16)
                        }
                        .transition(.opacity.combined(with: .scale(scale: 0.94)))
                    }
                }
            }
            StoryHeadline(
                title: "Zeit wird zur Währung",
                subtitle: "Bei TIMEPAY sind Minuten deine Währung."
            )
        }
    }

    private var scenePay: some View {
        VStack(spacing: 18) {
            StoryStage(height: 280) {
                OnboardingDemo.PayFlow()
                    .padding(.horizontal, 10)
            }
            StoryHeadline(
                title: "Bewusst bezahlen",
                subtitle: "Du entscheidest bewusst, wann du deine Bildschirmzeit nutzt."
            )
        }
    }

    private var scenePrinciple: some View {
        VStack(spacing: 18) {
            StoryStage(height: 260) {
                OnboardingDemo.CardBalance(balance: 120)
                    .padding(.horizontal, 12)
            }
            StoryHeadline(
                title: "Das Prinzip",
                subtitle: "TIMEPAY macht Bildschirmzeit sichtbar, planbar und bewusster."
            )
        }
    }
}
