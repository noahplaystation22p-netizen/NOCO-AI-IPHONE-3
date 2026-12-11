import SwiftUI

/// Clean TIMEPAY wallet card — liquid glass, animated minute count.
struct VirtualTimeCard: View {
    let balance: Int
    @State private var shine = false
    @State private var displayed = 0
    @State private var breathe = false

    var body: some View {
        ZStack(alignment: .leading) {
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [
                            Color(red: 0.08, green: 0.14, blue: 0.28),
                            Color(red: 0.05, green: 0.08, blue: 0.16)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )

            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .fill(.ultraThinMaterial.opacity(0.35))

            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [Color.white.opacity(shine ? 0.18 : 0.06), .clear, Color.white.opacity(0.04)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )

            // Soft cyan rim pulse
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .strokeBorder(TimepayTheme.accentCyan.opacity(breathe ? 0.35 : 0.12), lineWidth: 1.2)
                .blur(radius: 0.2)

            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .strokeBorder(
                    LinearGradient(
                        colors: [Color.white.opacity(0.35), Color.white.opacity(0.08)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 1
                )

            VStack(alignment: .leading, spacing: 18) {
                HStack {
                    Text("TIMEPAY")
                        .font(.system(size: 14, weight: .bold, design: .rounded))
                        .tracking(2)
                        .foregroundStyle(.white.opacity(0.7))
                    Spacer()
                    Image(systemName: "wave.3.right")
                        .foregroundStyle(TimepayTheme.accentCyan)
                        .symbolEffect(.pulse, isActive: true)
                }

                Spacer()

                Text("\(displayed)")
                    .font(.system(size: 56, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                    .contentTransition(.numericText())
                    .shadow(color: TimepayTheme.accentCyan.opacity(breathe ? 0.35 : 0.1), radius: breathe ? 18 : 6)

                Text("Minuten")
                    .font(.system(size: 15, weight: .medium, design: .rounded))
                    .foregroundStyle(.white.opacity(0.55))
            }
            .padding(24)
        }
        .frame(height: 200)
        .shadow(color: TimepayTheme.accentBlue.opacity(0.25), radius: 24, y: 12)
        .onAppear {
            displayed = 0
            withAnimation(.easeInOut(duration: 2.4).repeatForever(autoreverses: true)) {
                shine = true
                breathe = true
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
        guard delta != 0 else {
            displayed = target
            return
        }
        let steps = min(abs(delta), 28)
        let stepDuration = 0.55 / Double(max(steps, 1))
        for i in 1...steps {
            DispatchQueue.main.asyncAfter(deadline: .now() + stepDuration * Double(i)) {
                withAnimation(.easeOut(duration: 0.1)) {
                    displayed = start + (delta * i) / steps
                }
            }
        }
    }
}
