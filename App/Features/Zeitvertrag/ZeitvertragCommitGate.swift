import SwiftUI
import SwiftData

/// Multi-step commit: read → checks → Face ID → signature → start.
struct ZeitvertragCommitGate: View {
    @Environment(\.modelContext) private var modelContext
    let contract: Zeitvertrag
    let days: Int
    var onFinished: (_ ok: Bool, _ message: String) -> Void

    @State private var step = 0
    @State private var readLeft = 6
    @State private var checks = [false, false, false]
    @State private var signature = ""
    @State private var busy = false
    @State private var error = ""
    @State private var appear = false

    private var econ: ZeitvertragEconomics {
        ZeitvertragService.previewEconomics(for: contract, days: days)
    }

    var body: some View {
        ZStack {
            LiquidGlassBackground()
            VStack(alignment: .leading, spacing: 18) {
                Text(stepTitle)
                    .font(.system(size: 26, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                    .scaleEffect(appear ? 1 : 0.96)

                ScrollView {
                    VStack(alignment: .leading, spacing: 14) {
                        switch step {
                        case 0: summaryBlock
                        case 1: confirmBlock
                        default: signBlock
                        }
                    }
                }

                if !error.isEmpty {
                    Text(error)
                        .font(.system(size: 13, weight: .semibold, design: .rounded))
                        .foregroundStyle(TimepayTheme.danger)
                }

                Button {
                    Task { await advance() }
                } label: {
                    Text(primaryTitle)
                        .font(.system(size: 17, weight: .bold, design: .rounded))
                        .foregroundStyle(.black)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 15)
                        .background(canAdvance ? TimepayTheme.accentCyan : Color.white.opacity(0.25), in: Capsule())
                }
                .buttonStyle(GlassPrimaryButtonStyle())
                .disabled(!canAdvance || busy)

                Button("Abbrechen") { onFinished(false, "Abgebrochen") }
                    .font(.system(size: 14, weight: .semibold, design: .rounded))
                    .foregroundStyle(TimepayTheme.textSecondary)
                    .frame(maxWidth: .infinity)
            }
            .padding(22)
        }
        .preferredColorScheme(.dark)
        .onAppear {
            withAnimation(TimepayMotion.hero) { appear = true }
            tickRead()
        }
    }

    private var stepTitle: String {
        switch step {
        case 0: return "Zusammenfassung"
        case 1: return "Bewusst bestätigen"
        default: return "Unterschreiben"
        }
    }

    private var primaryTitle: String {
        switch step {
        case 0: return readLeft > 0 ? "Lesen … \(readLeft)s" : "Weiter"
        case 1: return "Face ID · Weiter"
        default: return "Vertrag starten (−\(econ.entryFee) Min)"
        }
    }

    private var canAdvance: Bool {
        switch step {
        case 0: return readLeft <= 0
        case 1: return checks.allSatisfy(\.self)
        default: return signature.trimmingCharacters(in: .whitespacesAndNewlines).count >= 2 && !busy
        }
    }

    private var summaryBlock: some View {
        GlassCard(padding: 14, corner: 18) {
            VStack(alignment: .leading, spacing: 8) {
                row("Titel", contract.title)
                row("Dauer", "\(days) Tage")
                row("Einsatz", "\(econ.entryFee) Min")
                row("Belohnung", econ.eligibleForReward ? "\(econ.rewardMinutes) Min" : "keine")
                row("Strafe", "\(econ.penaltyMinutes) Min")
                row("Regeln", "\(contract.enabledRuleCount) aktiv")
                Text("Während der Laufzeit sind gewählte Einstellungen gesperrt („vom Vertrag gedeckt“).")
                    .font(.system(size: 12, weight: .medium, design: .rounded))
                    .foregroundStyle(TimepayTheme.textSecondary)
                    .padding(.top, 4)
            }
        }
    }

    private var confirmBlock: some View {
        GlassCard(padding: 14, corner: 18) {
            VStack(alignment: .leading, spacing: 12) {
                check(0, "Ich verstehe Einsatz, Belohnung und Strafe.")
                check(1, "Ich kann den Vertrag nur mit Strafe kündigen.")
                check(2, "Verfehlte Tagespflichten brechen den Vertrag.")
            }
        }
    }

    private var signBlock: some View {
        GlassCard(padding: 14, corner: 18) {
            VStack(alignment: .leading, spacing: 10) {
                Text("Dein Name / Kürzel als Unterschrift")
                    .font(.system(size: 13, weight: .semibold, design: .rounded))
                    .foregroundStyle(TimepayTheme.textSecondary)
                TextField("Unterschrift", text: $signature)
                    .font(.system(size: 22, weight: .bold, design: .serif))
                    .foregroundStyle(.white)
                    .padding(12)
                    .background(Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 12))
                Text("Mit Start wird der Einsatz sofort abgebucht.")
                    .font(.system(size: 12, weight: .medium, design: .rounded))
                    .foregroundStyle(TimepayTheme.textSecondary)
            }
        }
    }

    private func row(_ k: String, _ v: String) -> some View {
        HStack {
            Text(k).foregroundStyle(TimepayTheme.textSecondary)
            Spacer()
            Text(v).foregroundStyle(.white).fontWeight(.bold)
        }
        .font(.system(size: 14, weight: .medium, design: .rounded))
    }

    private func check(_ i: Int, _ text: String) -> some View {
        Button {
            checks[i].toggle()
            PaymentHaptics.soft()
        } label: {
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: checks[i] ? "checkmark.circle.fill" : "circle")
                    .foregroundStyle(checks[i] ? TimepayTheme.success : TimepayTheme.textSecondary)
                Text(text)
                    .font(.system(size: 14, weight: .semibold, design: .rounded))
                    .foregroundStyle(.white)
                    .multilineTextAlignment(.leading)
            }
        }
        .buttonStyle(.plain)
    }

    private func tickRead() {
        guard step == 0, readLeft > 0 else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1) {
            if readLeft > 0 {
                readLeft -= 1
                tickRead()
            }
        }
    }

    @MainActor
    private func advance() async {
        error = ""
        if step == 0 {
            step = 1
            return
        }
        if step == 1 {
            busy = true
            let ok = await BiometricAuth.authorizeSensitive(reason: "Zeitvertrag bestätigen")
            busy = false
            guard ok else {
                error = "Face ID abgebrochen"
                PaymentHaptics.error()
                return
            }
            step = 2
            PaymentHaptics.success()
            return
        }
        busy = true
        let result = ZeitvertragService.start(
            contract: contract,
            days: days,
            signedName: signature,
            in: modelContext
        )
        busy = false
        onFinished(result.ok, result.message)
    }
}
