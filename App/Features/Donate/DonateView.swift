import SwiftUI
import SwiftData

struct DonateView: View {
    @Environment(\.modelContext) private var modelContext
    @State private var amount = 10
    @State private var step = 0
    @State private var busy = false
    @State private var error = ""
    @State private var showSuccess = false
    @State private var lastDonated = 0
    @State private var requestId = UUID().uuidString
    @State private var wave = false

    private var balance: Int { PaymentService.shared.balance(in: modelContext) }
    private var monthTotal: Int { PaymentService.shared.donatedThisMonth(in: modelContext) }

    var body: some View {
        ZStack {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 20) {
                    Text("Spenden")
                        .font(.system(size: 28, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)

                    Text("Zeit ist wertvoll. Verschenke sie sinnvoll.")
                        .font(.system(size: 20, weight: .semibold, design: .rounded))
                        .foregroundStyle(.white)

                    Text("Mit jeder Spende verzichtest du auf einen Teil deiner Bildschirmzeit und schaffst bewusst Raum für andere Dinge. Symbolisch — keine Geldspende.")
                        .font(.system(size: 14, weight: .medium, design: .rounded))
                        .foregroundStyle(TimepayTheme.textSecondary)

                    GlassCard(padding: 16, corner: 22) {
                        VStack(alignment: .leading, spacing: 12) {
                            if step == 0 {
                                Text("Minuten wählen")
                                    .font(.system(size: 13, weight: .semibold, design: .rounded))
                                    .foregroundStyle(TimepayTheme.textSecondary)
                                Stepper("\(amount) Min", value: $amount, in: 1...max(1, balance))
                                    .foregroundStyle(.white)
                                    .disabled(balance < 1)
                                summaryLines
                            } else {
                                Text("Zusammenfassung")
                                    .font(.system(size: 13, weight: .semibold, design: .rounded))
                                    .foregroundStyle(TimepayTheme.textSecondary)
                                summaryLines
                                Text("Die Minuten werden endgültig vom Hauptkonto abgezogen.")
                                    .font(.system(size: 13, weight: .medium, design: .rounded))
                                    .foregroundStyle(TimepayTheme.textSecondary)
                                    .padding(.top, 4)
                            }
                        }
                    }

                    if monthTotal > 0 {
                        Text("Du hast diesen Monat \(monthTotal) Minuten Bildschirmzeit verschenkt.")
                            .font(.system(size: 13, weight: .medium, design: .rounded))
                            .foregroundStyle(TimepayTheme.accentCyan)
                    }

                    if !error.isEmpty {
                        Text(error)
                            .font(.system(size: 13, weight: .semibold, design: .rounded))
                            .foregroundStyle(TimepayTheme.danger)
                    }

                    Button {
                        advance()
                    } label: {
                        Text(step == 0 ? "Weiter" : "Mit \(BiometricAuth.biometryLabel) spenden")
                            .font(.system(size: 16, weight: .bold, design: .rounded))
                            .foregroundStyle(.black)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                            .background(canDonate ? TimepayTheme.success.opacity(0.95) : Color.white.opacity(0.25), in: Capsule())
                    }
                    .buttonStyle(GlassPrimaryButtonStyle())
                    .disabled(!canDonate || busy)

                    if step > 0 {
                        Button("Zurück") { step = 0 }
                            .font(.system(size: 14, weight: .semibold, design: .rounded))
                            .foregroundStyle(TimepayTheme.textSecondary)
                            .frame(maxWidth: .infinity)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.top, 12)
                .padding(.bottom, 88)
            }

            if showSuccess {
                donateSuccessOverlay
            }
        }
        .onAppear {
            amount = min(10, max(1, balance))
            requestId = UUID().uuidString
        }
    }

    private var summaryLines: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Aktuelles Guthaben: \(balance) Min")
            Text("Deine Spende: \(amount) Min")
                .foregroundStyle(TimepayTheme.success)
            Text("Verbleibendes Guthaben: \(max(0, balance - amount)) Min")
        }
        .font(.system(size: 14, weight: .medium, design: .rounded))
        .foregroundStyle(.white)
    }

    private var canDonate: Bool { balance >= 1 && amount >= 1 && amount <= balance }

    private var donateSuccessOverlay: some View {
        ZStack {
            Color.black.opacity(0.55).ignoresSafeArea()
            Circle()
                .strokeBorder(TimepayTheme.success.opacity(0.45), lineWidth: 2)
                .frame(width: 180, height: 180)
                .scaleEffect(wave ? 2.2 : 0.5)
                .opacity(wave ? 0 : 1)
            VStack(spacing: 12) {
                Image(systemName: "heart.fill")
                    .font(.system(size: 36, weight: .semibold))
                    .foregroundStyle(TimepayTheme.success)
                Text("Danke, dass du deine Zeit bewusst einsetzt.")
                    .font(.system(size: 17, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                    .multilineTextAlignment(.center)
                Text("Du hast \(lastDonated) Minuten gespendet.")
                    .font(.system(size: 14, weight: .medium, design: .rounded))
                    .foregroundStyle(TimepayTheme.accentCyan)
                Text("Diese Minuten gehören jetzt wieder dir — als Zeit für das echte Leben.")
                    .font(.system(size: 13, weight: .medium, design: .rounded))
                    .foregroundStyle(TimepayTheme.textSecondary)
                    .multilineTextAlignment(.center)
            }
            .padding(24)
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
            .padding(.horizontal, 28)
        }
        .onAppear {
            withAnimation(.easeOut(duration: 1.4)) { wave = true }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.4) {
                withAnimation {
                    showSuccess = false
                    wave = false
                    step = 0
                    requestId = UUID().uuidString
                    amount = min(10, max(1, balance))
                }
            }
        }
    }

    private func advance() {
        if step == 0 {
            PaymentHaptics.light()
            step = 1
            return
        }
        busy = true
        Task {
            let ok = await BiometricAuth.authorizeSensitive(reason: "Zeitspende mit \(BiometricAuth.biometryLabel) bestätigen")
            await MainActor.run {
                guard ok else {
                    error = "Abgebrochen"
                    busy = false
                    PaymentHaptics.error()
                    return
                }
                let result = PaymentService.shared.donateMinutes(amountMinutes: amount, requestId: requestId, in: modelContext)
                busy = false
                if result.success {
                    lastDonated = amount
                    error = ""
                    PaymentHaptics.success()
                    if PaymentService.shared.settings(in: modelContext).soundEnabled {
                        PaymentSoundPlayer.shared.playDonate()
                    }
                    showSuccess = true
                } else {
                    error = result.message
                    PaymentHaptics.error()
                }
            }
        }
    }
}
