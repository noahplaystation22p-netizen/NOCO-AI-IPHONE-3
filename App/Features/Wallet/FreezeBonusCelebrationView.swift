import SwiftUI

/// Thaw celebration after a completed freeze credits the Freeze Bonus.
struct FreezeBonusCelebrationView: View {
    let bonusMinutes: Int
    var onDone: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var phase = 0
    @State private var iceOpacity: Double = 1
    @State private var bonusScale: CGFloat = 0.4
    @State private var bonusOpacity: Double = 0
    @State private var flyProgress: CGFloat = 0
    @State private var showCheck = false
    @State private var walletBump = false

    var body: some View {
        ZStack {
            LiquidGlassBackground()

            VStack(spacing: 22) {
                Spacer(minLength: 20)

                ZStack {
                    OnboardingDemo.CardBalance(balance: 90, maxHeight: 130)
                        .opacity(0.95)

                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [
                                    Color.cyan.opacity(0.28 * iceOpacity),
                                    Color.white.opacity(0.08 * iceOpacity)
                                ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .overlay {
                            Image(systemName: "snowflake")
                                .font(.system(size: 36, weight: .semibold))
                                .foregroundStyle(TimepayTheme.accentCyan.opacity(iceOpacity))
                                .symbolEffect(.pulse, isActive: !reduceMotion && iceOpacity > 0.4)
                        }
                        .padding(.horizontal, 36)
                        .opacity(iceOpacity)
                        .allowsHitTesting(false)

                    Text("+\(bonusMinutes) Min")
                        .font(.system(size: 28, weight: .heavy, design: .rounded))
                        .foregroundStyle(TimepayTheme.accentCyan)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 10)
                        .background(.ultraThinMaterial, in: Capsule())
                        .overlay(Capsule().strokeBorder(TimepayTheme.accentCyan.opacity(0.55), lineWidth: 1))
                        .scaleEffect(bonusScale)
                        .opacity(bonusOpacity)
                        .offset(y: flyProgress * 110)
                        .shadow(color: TimepayTheme.accentCyan.opacity(0.45 * bonusOpacity), radius: 16)
                }
                .frame(height: 200)

                VStack(spacing: 10) {
                    Text("Deine Zeit hat sich gelohnt!")
                        .font(.system(size: 26, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                        .multilineTextAlignment(.center)

                    Text(
                        "Du hast dein Konto erfolgreich eingefroren und dafür \(bonusMinutes) zusätzliche Minute\(bonusMinutes == 1 ? "" : "n") verdient."
                    )
                    .font(.system(size: 15, weight: .medium, design: .rounded))
                    .foregroundStyle(TimepayTheme.textSecondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 8)

                    if showCheck {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.system(size: 44, weight: .semibold))
                            .foregroundStyle(TimepayTheme.success)
                            .symbolEffect(.bounce, value: showCheck)
                            .transition(.scale.combined(with: .opacity))
                    }

                    HStack(spacing: 8) {
                        Image(systemName: "wallet.pass.fill")
                            .foregroundStyle(TimepayTheme.accentCyan)
                        Text("Wallet")
                            .font(.system(size: 14, weight: .semibold, design: .rounded))
                            .foregroundStyle(.white)
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .background(.ultraThinMaterial, in: Capsule())
                    .scaleEffect(walletBump ? 1.08 : 1)
                }
                .padding(.horizontal, 22)

                Spacer()

                Button {
                    PaymentHaptics.medium()
                    onDone()
                } label: {
                    Text("Weiter")
                        .font(.system(size: 17, weight: .bold, design: .rounded))
                        .foregroundStyle(.black)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .background {
                            Capsule()
                                .fill(.ultraThinMaterial)
                                .overlay(Capsule().fill(Color.white.opacity(0.92)))
                        }
                }
                .buttonStyle(GlassPrimaryButtonStyle())
                .padding(.horizontal, 22)
                .padding(.bottom, 28)
                .opacity(showCheck ? 1 : 0.55)
            }
        }
        .preferredColorScheme(.dark)
        .onAppear { runSequence() }
    }

    private func runSequence() {
        phase = 0
        iceOpacity = 1
        bonusScale = 0.4
        bonusOpacity = 0
        flyProgress = 0
        showCheck = false
        walletBump = false

        let melt = reduceMotion ? 0.25 : 1.15
        let glow = reduceMotion ? 0.2 : 0.55
        let fly = reduceMotion ? 0.25 : 0.75

        withAnimation(.easeInOut(duration: melt)) {
            iceOpacity = 0
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + melt * 0.55) {
            withAnimation(reduceMotion ? .easeOut(duration: glow) : .spring(response: 0.48, dampingFraction: 0.72)) {
                bonusOpacity = 1
                bonusScale = 1
            }
            PaymentHaptics.medium()
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + melt + glow * 0.4) {
            withAnimation(.easeInOut(duration: fly)) {
                flyProgress = 1
                bonusOpacity = 0.15
                bonusScale = 0.55
            }
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + melt + glow * 0.4 + fly) {
            withAnimation(.spring(response: 0.4, dampingFraction: 0.7)) {
                walletBump = true
                showCheck = true
            }
            PaymentHaptics.success()
            PaymentSoundPlayer.shared.playSuccess()
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                withAnimation { walletBump = false }
            }
        }
    }
}
