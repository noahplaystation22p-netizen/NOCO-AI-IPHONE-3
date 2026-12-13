import SwiftUI

/// Press-and-hold, then swipe up/down without releasing to step 1 ↔ 5 ↔ 10.
struct AmountHoldSwitcher: View {
    @Binding var minutes: Int
    var enabled: Bool = true
    /// Compact chrome so the switcher doesn't compete with the main pay message.
    var compact: Bool = false

    private let steps = [1, 5, 10]
    @Namespace private var selectionNS
    @State private var holding = false
    @State private var lastStepIndex: Int = 0

    var body: some View {
        VStack(spacing: compact ? 2 : 4) {
            ForEach(Array(steps.reversed().enumerated()), id: \.element) { _, step in
                stepRow(step)
            }
        }
        .padding(compact ? 6 : 8)
        .frame(width: compact ? 64 : 78)
        .modifier(HoldSwitcherChrome(holding: holding, compact: compact))
        .scaleEffect(holding ? 1.05 : 1.0)
        .opacity(enabled ? 1 : 0.4)
        .animation(TimepayMotion.snappy, value: holding)
        .animation(TimepayMotion.settle, value: minutes)
        .highPriorityGesture(holdSwipeGesture, including: enabled ? .all : .none)
        .accessibilityLabel("Betrag \(minutes) Minuten")
        .accessibilityHint("Gedrückt halten und nach oben oder unten wischen")
        .onAppear {
            lastStepIndex = nearestIndex(minutes)
            minutes = steps[lastStepIndex]
        }
        .sensoryFeedback(.selection, trigger: minutes)
    }

    private func stepRow(_ step: Int) -> some View {
        let selected = minutes == step
        let big: CGFloat = compact ? 18 : 22
        let small: CGFloat = compact ? 14 : 16
        let rowH: CGFloat = compact ? (selected || holding ? 30 : 26) : (selected || holding ? 38 : 32)
        return Text("\(step)")
            .font(.system(size: selected ? big : small, weight: selected ? .bold : .semibold, design: .rounded).monospacedDigit())
            .foregroundStyle(selected ? Color.black.opacity(0.9) : Color.white.opacity(holding ? 0.7 : 0.45))
            .frame(maxWidth: .infinity)
            .frame(height: rowH)
            .background {
                if selected {
                    Capsule(style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [TimepayTheme.accentCyan, TimepayTheme.accentBlueSoft],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .overlay {
                            Capsule(style: .continuous)
                                .strokeBorder(Color.white.opacity(0.35), lineWidth: 0.8)
                        }
                        .matchedGeometryEffect(id: "amountSelection", in: selectionNS)
                        .shadow(color: TimepayTheme.accentCyan.opacity(0.45), radius: holding ? 10 : 6, y: 2)
                }
            }
            .contentTransition(.numericText())
    }

    private var holdSwipeGesture: some Gesture {
        DragGesture(minimumDistance: 0, coordinateSpace: .local)
            .onChanged { value in
                guard enabled else { return }
                if !holding {
                    holding = true
                    PaymentHaptics.holdStart()
                    lastStepIndex = nearestIndex(minutes)
                }
                let delta = -value.translation.height
                let stepsMoved = Int((delta / 26.0).rounded(.towardZero))
                let newIndex = min(steps.count - 1, max(0, lastStepIndex + stepsMoved))
                let newMinutes = steps[newIndex]
                if newMinutes != minutes {
                    withAnimation(TimepayMotion.snappy) {
                        minutes = newMinutes
                    }
                    PaymentHaptics.stepChange()
                }
            }
            .onEnded { _ in
                withAnimation(TimepayMotion.settle) {
                    holding = false
                }
                lastStepIndex = nearestIndex(minutes)
                if enabled { PaymentHaptics.soft() }
            }
    }

    private func nearestIndex(_ value: Int) -> Int {
        if let exact = steps.firstIndex(of: value) { return exact }
        return steps.enumerated().min(by: { abs($0.element - value) < abs($1.element - value) })?.offset ?? 0
    }
}

private struct HoldSwitcherChrome: ViewModifier {
    var holding: Bool
    var compact: Bool = false

    private var corner: CGFloat { compact ? 18 : 24 }

    func body(content: Content) -> some View {
        if #available(iOS 26.0, *) {
            content
                .glassEffect(
                    .regular.tint(TimepayTheme.accentBlue.opacity(holding ? 0.34 : 0.2)).interactive(),
                    in: .rect(cornerRadius: corner)
                )
                .shadow(color: Color.black.opacity(0.28), radius: holding ? 14 : 10, y: 8)
        } else {
            content
                .background {
                    RoundedRectangle(cornerRadius: corner, style: .continuous)
                        .fill(.ultraThinMaterial)
                        .overlay {
                            RoundedRectangle(cornerRadius: corner, style: .continuous)
                                .fill(
                                    LinearGradient(
                                        colors: [
                                            Color.white.opacity(holding ? 0.16 : 0.1),
                                            TimepayTheme.accentBlue.opacity(holding ? 0.2 : 0.1)
                                        ],
                                        startPoint: .top,
                                        endPoint: .bottom
                                    )
                                )
                        }
                        .overlay {
                            RoundedRectangle(cornerRadius: corner, style: .continuous)
                                .strokeBorder(
                                    LinearGradient(
                                        colors: [
                                            Color.white.opacity(0.4),
                                            TimepayTheme.accentCyan.opacity(0.35),
                                            Color.white.opacity(0.12)
                                        ],
                                        startPoint: .topLeading,
                                        endPoint: .bottomTrailing
                                    ),
                                    lineWidth: 1
                                )
                        }
                        .shadow(color: Color.black.opacity(0.3), radius: holding ? 16 : 10, y: 8)
                }
        }
    }
}
