import SwiftUI

/// Press-and-hold, then swipe up/down without releasing to step 1 ↔ 5 ↔ 10.
struct AmountHoldSwitcher: View {
    @Binding var minutes: Int
    var enabled: Bool = true

    private let steps = [1, 5, 10]
    @State private var holding = false
    @State private var glow = false
    @State private var lastStepIndex: Int = 0

    var body: some View {
        ZStack {
            Capsule()
                .fill(.ultraThinMaterial)
                .overlay {
                    Capsule()
                        .fill(
                            LinearGradient(
                                colors: [
                                    TimepayTheme.accentCyan.opacity(holding ? 0.35 : 0.12),
                                    TimepayTheme.accentBlue.opacity(holding ? 0.28 : 0.08)
                                ],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                }
                .overlay {
                    Capsule()
                        .strokeBorder(
                            holding
                                ? TimepayTheme.accentCyan.opacity(0.85)
                                : Color.white.opacity(0.22),
                            lineWidth: holding ? 1.6 : 1
                        )
                }
                .shadow(color: TimepayTheme.accentCyan.opacity(holding || glow ? 0.55 : 0.15), radius: holding ? 16 : 8)

            VStack(spacing: 2) {
                Image(systemName: "chevron.up")
                    .font(.system(size: 9, weight: .bold))
                    .foregroundStyle(.white.opacity(holding ? 0.9 : 0.35))
                Text("\(minutes)")
                    .font(.system(size: 22, weight: .bold, design: .rounded).monospacedDigit())
                    .foregroundStyle(.white)
                    .contentTransition(.numericText())
                    .scaleEffect(holding ? 1.12 : 1.0)
                Text("Min")
                    .font(.system(size: 10, weight: .semibold, design: .rounded))
                    .foregroundStyle(.white.opacity(0.7))
                Image(systemName: "chevron.down")
                    .font(.system(size: 9, weight: .bold))
                    .foregroundStyle(.white.opacity(holding ? 0.9 : 0.35))
            }
        }
        .frame(width: 64, height: 88)
        .scaleEffect(holding ? 1.06 : 1.0)
        .opacity(enabled ? 1 : 0.35)
        .animation(.spring(response: 0.28, dampingFraction: 0.72), value: holding)
        .animation(.spring(response: 0.28, dampingFraction: 0.72), value: minutes)
        .highPriorityGesture(holdSwipeGesture, including: enabled ? .all : .none)
        .accessibilityLabel("Betrag \(minutes) Minuten")
        .accessibilityHint("Gedrückt halten und nach oben oder unten wischen")
        .onAppear {
            lastStepIndex = nearestIndex(minutes)
            minutes = steps[lastStepIndex]
        }
    }

    private var holdSwipeGesture: some Gesture {
        DragGesture(minimumDistance: 0, coordinateSpace: .local)
            .onChanged { value in
                guard enabled else { return }
                if !holding {
                    holding = true
                    glow = true
                    PaymentHaptics.holdStart()
                    lastStepIndex = nearestIndex(minutes)
                }
                let delta = -value.translation.height
                let stepsMoved = Int((delta / 28.0).rounded(.towardZero))
                let newIndex = min(steps.count - 1, max(0, lastStepIndex + stepsMoved))
                let newMinutes = steps[newIndex]
                if newMinutes != minutes {
                    minutes = newMinutes
                    PaymentHaptics.stepChange()
                    glow.toggle()
                }
            }
            .onEnded { _ in
                holding = false
                glow = false
                lastStepIndex = nearestIndex(minutes)
                if enabled { PaymentHaptics.soft() }
            }
    }

    private func nearestIndex(_ value: Int) -> Int {
        if let exact = steps.firstIndex(of: value) { return exact }
        return steps.enumerated().min(by: { abs($0.element - value) < abs($1.element - value) })?.offset ?? 0
    }
}
