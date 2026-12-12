import SwiftUI
import SwiftData

/// Hard commitment: disable Aufstocken until a chosen unlock time. 4 confirms + read delay + 2× Face ID.
struct DisableTopUpSheet: View {
    var onDone: (Bool) -> Void

    @Environment(\.modelContext) private var modelContext
    @State private var duration: TopUpLockDuration = .h24
    @State private var step = 0
    @State private var readSecondsLeft = 8
    @State private var confirms = [false, false, false, false]
    @State private var errorText: String?
    @State private var busy = false

    private let confirmLabels = [
        "Ich will Aufstocken bewusst sperren.",
        "Ich kann mir dann keine Extra-Minuten mehr geben.",
        "Vor Ablauf der Frist gibt es keinen normalen Weg zurück.",
        "Nur „App zurücksetzen“ (mit Face ID) kann die Sperre früher lösen."
    ]

    var body: some View {
        NavigationStack {
            ZStack {
                LiquidGlassBackground()
                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        Text("Aufstocken sperren")
                            .font(.system(size: 28, weight: .bold, design: .rounded))
                            .foregroundStyle(.white)

                        Text("Ehrlichkeit mit dir selbst: danach nur noch Gehalt / vorhandenes Guthaben — keine manuellen Minuten.")
                            .font(.system(size: 14, weight: .medium, design: .rounded))
                            .foregroundStyle(TimepayTheme.textSecondary)

                        GlassCard {
                            VStack(alignment: .leading, spacing: 10) {
                                Text("ERST WIEDER AKTIVIERBAR NACH")
                                    .font(.system(size: 11, weight: .bold, design: .rounded))
                                    .tracking(1.1)
                                    .foregroundStyle(TimepayTheme.textSecondary)

                                Picker("Dauer", selection: $duration) {
                                    ForEach(TopUpLockDuration.allCases) { d in
                                        Text(d.label).tag(d)
                                    }
                                }
                                .pickerStyle(.wheel)
                                .frame(height: 140)
                                .disabled(step > 0)
                            }
                        }

                        if step >= 1 {
                            GlassCard {
                                VStack(alignment: .leading, spacing: 12) {
                                    ForEach(0..<4, id: \.self) { i in
                                        Toggle(isOn: bindingConfirm(i)) {
                                            Text(confirmLabels[i])
                                                .font(.system(size: 14, weight: .semibold, design: .rounded))
                                                .foregroundStyle(.white)
                                                .fixedSize(horizontal: false, vertical: true)
                                        }
                                        .tint(TimepayTheme.danger)
                                        .disabled(readSecondsLeft > 0)
                                    }
                                }
                            }
                        }

                        if step >= 1, readSecondsLeft > 0 {
                            Text("Bitte lies alles — noch \(readSecondsLeft)s")
                                .font(.system(size: 13, weight: .bold, design: .rounded))
                                .foregroundStyle(TimepayTheme.accentCyan)
                                .contentTransition(.numericText())
                        }

                        if let errorText {
                            Text(errorText)
                                .font(.system(size: 13, weight: .semibold, design: .rounded))
                                .foregroundStyle(TimepayTheme.danger)
                        }

                        Button {
                            Task { await advance() }
                        } label: {
                            Text(primaryTitle)
                                .font(.system(size: 17, weight: .bold, design: .rounded))
                                .foregroundStyle(.white)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 16)
                                .background(TimepayTheme.danger.opacity(0.9), in: Capsule())
                        }
                        .buttonStyle(GlassPrimaryButtonStyle())
                        .disabled(busy || !canAdvance)
                        .opacity(canAdvance && !busy ? 1 : 0.45)

                        Button("Abbrechen") { onDone(false) }
                            .font(.system(size: 15, weight: .medium, design: .rounded))
                            .foregroundStyle(TimepayTheme.textSecondary)
                            .frame(maxWidth: .infinity)
                    }
                    .padding(22)
                }
            }
            .toolbar(.hidden, for: .navigationBar)
        }
        .preferredColorScheme(.dark)
    }

    private var primaryTitle: String {
        switch step {
        case 0: return "Weiter — ich verstehe die Konsequenzen"
        case 1:
            if readSecondsLeft > 0 { return "Bitte lesen… \(readSecondsLeft)s" }
            return "Face ID 1/2"
        default:
            return "Face ID 2/2 — endgültig sperren"
        }
    }

    private var canAdvance: Bool {
        switch step {
        case 0: return true
        case 1: return readSecondsLeft == 0 && confirms.allSatisfy(\.self)
        case 2: return confirms.allSatisfy(\.self)
        default: return false
        }
    }

    private func bindingConfirm(_ i: Int) -> Binding<Bool> {
        Binding(
            get: { confirms[i] },
            set: { confirms[i] = $0 }
        )
    }

    @MainActor
    private func advance() async {
        busy = true
        defer { busy = false }
        errorText = nil

        switch step {
        case 0:
            step = 1
            readSecondsLeft = 8
            for _ in 0..<8 {
                try? await Task.sleep(nanoseconds: 1_000_000_000)
                readSecondsLeft = max(0, readSecondsLeft - 1)
            }
        case 1:
            PaymentHaptics.rigid()
            let ok = await BiometricAuth.authorizePayment()
            guard ok else {
                errorText = "Face ID 1 abgebrochen"
                PaymentHaptics.error()
                return
            }
            PaymentHaptics.success()
            step = 2
        case 2:
            PaymentHaptics.rigid()
            try? await Task.sleep(nanoseconds: 700_000_000)
            let ok = await BiometricAuth.authorizePayment()
            guard ok else {
                errorText = "Face ID 2 abgebrochen"
                PaymentHaptics.error()
                return
            }
            PaymentService.shared.lockTopUp(for: duration, in: modelContext)
            PaymentHaptics.success()
            onDone(true)
        default:
            break
        }
    }
}
