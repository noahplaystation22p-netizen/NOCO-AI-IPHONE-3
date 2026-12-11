import SwiftUI

/// Full-bleed balance hero — no card/window. Count-up + glow morph.
struct AnimatedBalanceHero: View {
    let balance: Int

    @State private var displayed = 0
    @State private var glow = false
    @State private var appear = false

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("ZEITGUTHABEN")
                .font(.system(size: 12, weight: .bold, design: .rounded))
                .tracking(2)
                .foregroundStyle(TimepayTheme.textSecondary)

            HStack(alignment: .lastTextBaseline, spacing: 10) {
                Text("\(displayed)")
                    .font(.system(size: 84, weight: .bold, design: .rounded))
                    .foregroundStyle(TimepayTheme.accentGradient)
                    .contentTransition(.numericText(countsDown: false))
                    .shadow(color: TimepayTheme.accentBlue.opacity(glow ? 0.7 : 0.25), radius: glow ? 28 : 10)
                    .scaleEffect(appear ? 1 : 0.86)
                    .opacity(appear ? 1 : 0)

                Text("Min")
                    .font(.system(size: 24, weight: .semibold, design: .rounded))
                    .foregroundStyle(TimepayTheme.accentCyan.opacity(0.85))
                    .padding(.bottom, 14)
                    .opacity(appear ? 1 : 0)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, 8)
        .onAppear {
            withAnimation(.spring(response: 0.55, dampingFraction: 0.78)) {
                appear = true
            }
            withAnimation(.easeInOut(duration: 1.6).repeatForever(autoreverses: true)) {
                glow = true
            }
            animateCount(to: balance)
        }
        .onChange(of: balance) { _, newValue in
            animateCount(to: newValue)
        }
    }

    private func animateCount(to target: Int) {
        let start = displayed
        let delta = target - start
        guard delta != 0 else { return }
        let steps = min(abs(delta), 24)
        let stepDuration = 0.45 / Double(max(steps, 1))
        for i in 1...steps {
            DispatchQueue.main.asyncAfter(deadline: .now() + stepDuration * Double(i)) {
                withAnimation(.easeOut(duration: 0.12)) {
                    displayed = start + (delta * i) / steps
                }
            }
        }
    }
}
