import SwiftUI

struct PaymentView: View {
    @ObservedObject var flow: PaymentFlowModel
    var onClose: () -> Void

    var body: some View {
        ZStack {
            TimepayTheme.backgroundGradient.ignoresSafeArea()

            VStack(spacing: 28) {
                Text("TIMEPAY")
                    .font(.system(size: 18, weight: .semibold, design: .rounded))
                    .tracking(4)
                    .foregroundStyle(TimepayTheme.textSecondary)
                    .padding(.top, 24)

                Spacer()

                PaymentOrb(phase: flow.phase)
                    .frame(width: 180, height: 180)

                Text(statusTitle)
                    .font(.system(size: 26, weight: .semibold, design: .rounded))
                    .foregroundStyle(TimepayTheme.textPrimary)
                    .multilineTextAlignment(.center)
                    .animation(.easeInOut(duration: 0.25), value: flow.phase)

                Text("\(flow.amountMinutes) Minuten")
                    .font(.system(size: 44, weight: .bold, design: .rounded))
                    .foregroundStyle(TimepayTheme.accentGradient)

                if case .declined(let message) = flow.phase {
                    Text(message)
                        .font(.system(size: 15, weight: .medium, design: .rounded))
                        .foregroundStyle(TimepayTheme.danger)
                        .padding(.top, 4)
                } else if flow.phase == .success {
                    Text("Freischaltung wird ausgelöst")
                        .font(.system(size: 15, weight: .medium, design: .rounded))
                        .foregroundStyle(TimepayTheme.success)
                }

                Spacer()

                if isTerminal {
                    Button(action: onClose) {
                        Text("Fertig")
                            .font(.system(size: 17, weight: .semibold, design: .rounded))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 16)
                            .background(TimepayTheme.accentGradient)
                            .foregroundStyle(.white)
                            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                    }
                    .padding(.horizontal, 24)
                    .padding(.bottom, 32)
                }
            }
        }
    }

    private var isTerminal: Bool {
        switch flow.phase {
        case .success, .declined: return true
        default: return false
        }
    }

    private var statusTitle: String {
        switch flow.phase {
        case .idle: return "Bereit"
        case .detected: return "NFC erkannt"
        case .connecting: return "Verbindung hergestellt"
        case .checking: return "Guthaben wird überprüft"
        case .processing: return "Zahlung wird verarbeitet"
        case .success: return "Zahlung erfolgreich"
        case .declined: return "Zahlung abgelehnt"
        }
    }
}

private struct PaymentOrb: View {
    let phase: PayPhase

    @State private var pulse = false

    var body: some View {
        ZStack {
            Circle()
                .fill(TimepayTheme.accentGradient.opacity(0.25))
                .scaleEffect(pulse ? 1.15 : 0.92)
                .blur(radius: 8)

            Circle()
                .strokeBorder(TimepayTheme.accentGradient, lineWidth: 3)
                .background(Circle().fill(Color.white.opacity(0.06)))

            Image(systemName: iconName)
                .font(.system(size: 54, weight: .medium))
                .foregroundStyle(iconColor)
                .scaleEffect(phase == .processing || phase == .checking ? 1.08 : 1.0)
                .animation(.easeInOut(duration: 0.35), value: phase)
        }
        .onAppear {
            withAnimation(.easeInOut(duration: 1.2).repeatForever(autoreverses: true)) {
                pulse = true
            }
        }
    }

    private var iconName: String {
        switch phase {
        case .success: return "checkmark"
        case .declined: return "xmark"
        default: return "wave.3.right"
        }
    }

    private var iconColor: Color {
        switch phase {
        case .success: return TimepayTheme.success
        case .declined: return TimepayTheme.danger
        default: return .white
        }
    }
}
