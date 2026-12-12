import SwiftUI
import SwiftData

/// Full-screen irreversible freeze surface — countdown + ice animation.
struct AccountFreezeOverlay: View {
    let reason: String
    let endDate: Date
    var bonusMinutes: Int = 0

    @State private var shimmer = false
    @State private var flake = false

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [
                    Color(red: 0.04, green: 0.12, blue: 0.22),
                    Color(red: 0.02, green: 0.06, blue: 0.12),
                    Color(red: 0.05, green: 0.14, blue: 0.2)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()

            // Soft frost veil
            Circle()
                .fill(TimepayTheme.accentCyan.opacity(0.12))
                .frame(width: 320, height: 320)
                .blur(radius: 50)
                .offset(y: -40)
                .scaleEffect(flake ? 1.08 : 0.92)
                .animation(.easeInOut(duration: 3.2).repeatForever(autoreverses: true), value: flake)

            VStack(spacing: 22) {
                Image(systemName: "snowflake")
                    .font(.system(size: 42, weight: .semibold))
                    .foregroundStyle(TimepayTheme.accentCyan)
                    .scaleEffect(flake ? 1.08 : 0.94)
                    .rotationEffect(.degrees(flake ? 8 : -8))
                    .animation(.easeInOut(duration: 2.4).repeatForever(autoreverses: true), value: flake)
                    .padding(.bottom, 4)

                Text("Konto eingefroren")
                    .font(.system(size: 28, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)

                if !reason.isEmpty {
                    Text(reason)
                        .font(.system(size: 16, weight: .medium, design: .rounded))
                        .foregroundStyle(TimepayTheme.textSecondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 28)
                }

                VStack(spacing: 6) {
                    Text(timerInterval: Date()...endDate, countsDown: true)
                        .font(.system(size: 56, weight: .bold, design: .rounded).monospacedDigit())
                        .foregroundStyle(.white)
                        .minimumScaleFactor(0.5)
                        .lineLimit(1)
                    if bonusMinutes > 0 {
                        Text("danach +\(bonusMinutes) Min")
                            .font(.system(size: 13, weight: .medium, design: .rounded))
                            .foregroundStyle(TimepayTheme.accentCyan.opacity(0.85))
                    }
                }
                .padding(.vertical, 8)
                .frame(maxWidth: .infinity)
                .background {
                    RoundedRectangle(cornerRadius: 28, style: .continuous)
                        .fill(.ultraThinMaterial)
                        .overlay {
                            RoundedRectangle(cornerRadius: 28, style: .continuous)
                                .strokeBorder(
                                    LinearGradient(
                                        colors: [
                                            Color.white.opacity(shimmer ? 0.45 : 0.12),
                                            TimepayTheme.accentCyan.opacity(0.35),
                                            Color.white.opacity(shimmer ? 0.1 : 0.35)
                                        ],
                                        startPoint: shimmer ? .topLeading : .bottomTrailing,
                                        endPoint: shimmer ? .bottomTrailing : .topLeading
                                    ),
                                    lineWidth: 1.2
                                )
                        }
                }
                    .padding(.horizontal, 28)

                Text("Zahlungen und App-Unlocks sind gesperrt.\nDas lässt sich nicht abbrechen.")
                    .font(.system(size: 13, weight: .medium, design: .rounded))
                    .foregroundStyle(TimepayTheme.textSecondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 32)
            }
        }
        .onAppear {
            flake = true
            withAnimation(.easeInOut(duration: 2.4).repeatForever(autoreverses: true)) {
                shimmer = true
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Konto eingefroren. \(reason)")
    }
}
