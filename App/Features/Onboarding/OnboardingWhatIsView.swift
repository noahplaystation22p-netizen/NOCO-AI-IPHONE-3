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
            VStack(spacing: 16) {
                Group {
                    switch index {
                    case 0: sceneIdea
                    case 1: sceneCurrency
                    case 2: scenePay
                    default: scenePrinciple
                    }
                }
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
        VStack(spacing: 14) {
            Text("TIMEPAY")
                .font(.system(size: 32, weight: .heavy, design: .rounded))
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
                .multilineTextAlignment(.center)

            StoryHeadline(
                title: "Was ist TIMEPAY?",
                subtitle: "Dein Wallet für bewusste Bildschirmzeit — in Minuten."
            )

            StoryStage(height: 148) {
                ZStack {
                    OnboardingDemo.CardBalance(balance: 120, maxHeight: 48)
                        .opacity(0.22)
                        .offset(y: 22)
                        .allowsHitTesting(false)
                    OnboardingDemo.WalletGlance(balance: 120)
                }
            }
        }
    }

    private var sceneCurrency: some View {
        VStack(spacing: 14) {
            StoryHeadline(
                title: "Zeit wird zur Währung",
                subtitle: "Bei TIMEPAY sind Minuten deine Währung."
            )

            StoryStage(height: 160) {
                ZStack {
                    if !clockToMinutes {
                        Image(systemName: "clock.fill")
                            .font(.system(size: 56, weight: .medium))
                            .foregroundStyle(TimepayTheme.accentCyan)
                            .symbolEffect(.pulse, isActive: !reduceMotion)
                            .transition(.scale.combined(with: .opacity))
                    } else {
                        VStack(spacing: 14) {
                            HStack(spacing: 6) {
                                ForEach(0..<5, id: \.self) { i in
                                    Text("1 Min")
                                        .font(.system(size: 11, weight: .bold, design: .rounded))
                                        .foregroundStyle(.white)
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 5)
                                        .background(TimepayTheme.accentCyan.opacity(0.4), in: Capsule())
                                        .offset(y: reduceMotion ? 0 : CGFloat(i % 2 == 0 ? -5 : 5))
                                }
                            }
                            MorphingSymbol(systemName: "arrow.down", size: 20, tint: TimepayTheme.accentCyan)
                            OnboardingDemo.WalletGlance(balance: 120)
                        }
                        .transition(.opacity.combined(with: .scale(scale: 0.92)))
                    }
                }
            }
        }
    }

    private var scenePay: some View {
        VStack(spacing: 14) {
            StoryHeadline(
                title: "Bewusst bezahlen",
                subtitle: "Volume, Face ID, fertig — die Karte bleibt im Hintergrund."
            )

            StoryStage(height: 172) {
                OnboardingDemo.PayFlow(compact: true)
            }
        }
    }

    private var scenePrinciple: some View {
        VStack(spacing: 14) {
            StoryHeadline(
                title: "Das Prinzip",
                subtitle: "TIMEPAY macht Bildschirmzeit sichtbar, planbar und bewusster."
            )

            StoryStage(height: 140) {
                OnboardingDemo.WalletGlance(balance: 120)
            }
        }
    }
}