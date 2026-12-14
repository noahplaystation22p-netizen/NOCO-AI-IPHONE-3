import SwiftUI

/// Soft celebration when automatic daily time-donation removes minutes from the wallet.
struct AutoDonateCelebrationView: View {
    let minutes: Int
    var onDone: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var appear = false
    @State private var drift: CGFloat = 0

    var body: some View {
        ZStack {
            Color.black.opacity(0.72).ignoresSafeArea()

            VStack(spacing: 22) {
                ZStack {
                    Circle()
                        .fill(TimepayTheme.success.opacity(0.18))
                        .frame(width: 120, height: 120)
                        .scaleEffect(appear ? 1 : 0.7)
                    Image(systemName: "heart.fill")
                        .font(.system(size: 44, weight: .bold))
                        .foregroundStyle(TimepayTheme.success)
                        .offset(y: drift)
                }

                Text("−\(max(1, minutes)) Min")
                    .font(.system(size: 36, weight: .bold, design: .rounded).monospacedDigit())
                    .foregroundStyle(.white)
                    .opacity(appear ? 1 : 0)
                    .offset(y: appear ? 0 : 12)

                Text("Zeitspende für dein echtes Leben")
                    .font(.system(size: 16, weight: .semibold, design: .rounded))
                    .foregroundStyle(TimepayTheme.textSecondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 28)

                Text("Symbolisch — keine Geldspende. Die Minuten sind dauerhaft weg.")
                    .font(.system(size: 12, weight: .medium, design: .rounded))
                    .foregroundStyle(TimepayTheme.textSecondary.opacity(0.85))
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 32)

                Button(action: onDone) {
                    Text("Weiter")
                        .font(.system(size: 17, weight: .bold, design: .rounded))
                        .foregroundStyle(.black)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(TimepayTheme.accentCyan, in: Capsule())
                }
                .buttonStyle(GlassPrimaryButtonStyle())
                .padding(.horizontal, 40)
                .padding(.top, 8)
            }
        }
        .onAppear {
            PaymentHaptics.soft()
            if reduceMotion {
                appear = true
            } else {
                withAnimation(TimepayMotion.hero) { appear = true }
                withAnimation(.easeOut(duration: 1.4).repeatForever(autoreverses: true)) {
                    drift = -10
                }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 4.5) {
                onDone()
            }
        }
        .preferredColorScheme(.dark)
    }
}
