import SwiftUI
import SwiftData

struct SavingsIntroView: View {
    var onOpen: () -> Void
    var onCancel: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text("Sparkonto eröffnen")
                .font(.system(size: 26, weight: .bold, design: .rounded))
                .foregroundStyle(.white)
            Text("Lege Minuten bewusst zurück. Gesparte Zeit steht nicht für normale Zahlungen bereit — Auszahlen braucht Face ID und eine zusätzliche Bestätigung.")
                .font(.system(size: 15, weight: .medium, design: .rounded))
                .foregroundStyle(TimepayTheme.textSecondary)
            VStack(alignment: .leading, spacing: 10) {
                bullet("Einzahlen vom Hauptkonto")
                bullet("Auszahlen nur geschützt")
                bullet("Optional: Sparziel setzen")
            }
            Spacer()
            Button {
                PaymentHaptics.medium()
                onOpen()
            } label: {
                Text("Sparkonto erstellen")
                    .font(.system(size: 16, weight: .bold, design: .rounded))
                    .foregroundStyle(.black)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .background(TimepayTheme.accentCyan, in: Capsule())
            }
            .buttonStyle(GlassPrimaryButtonStyle())
            Button("Abbrechen", action: onCancel)
                .font(.system(size: 14, weight: .semibold, design: .rounded))
                .foregroundStyle(TimepayTheme.textSecondary)
                .frame(maxWidth: .infinity)
        }
        .padding(22)
        .background(TimepayTheme.backgroundTop.ignoresSafeArea())
        .preferredColorScheme(.dark)
    }

    private func bullet(_ text: String) -> some View {
        HStack(spacing: 10) {
            Image(systemName: "checkmark.circle.fill")
                .foregroundStyle(TimepayTheme.accentCyan)
            Text(text)
                .font(.system(size: 14, weight: .medium, design: .rounded))
                .foregroundStyle(.white)
        }
    }
}

struct SavingsAccountView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \LedgerTransaction.createdAt, order: .reverse) private var txs: [LedgerTransaction]

    @State private var showDeposit = false
    @State private var showWithdraw = false
    @State private var goalDraft = 300
    @State private var toast = ""
    @State private var celebrateGoal = false
    @State private var transferBurst = false
    @State private var transferBurstLabel = ""

    private var wallet: WalletState? {
        var d = FetchDescriptor<WalletState>()
        d.fetchLimit = 1
        return try? modelContext.fetch(d).first
    }

    private var savings: Int { wallet?.savingsBalanceMinutes ?? 0 }
    private var goal: Int { wallet?.savingsGoalMinutes ?? 0 }
    private var progress: Double {
        guard goal > 0 else { return 0 }
        return min(1, Double(savings) / Double(goal))
    }

    private var history: [LedgerTransaction] {
        txs.filter { note in
            let n = note.note ?? ""
            return n.hasPrefix("Sparkonto")
        }.prefix(20).map { $0 }
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 18) {
                HStack {
                    Text("Sparkonto")
                        .font(.system(size: 28, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                    Spacer()
                    Button("Fertig") { dismiss() }
                        .foregroundStyle(TimepayTheme.accentCyan)
                }

                GlassCard(padding: 20, corner: 28) {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("GUTHABEN")
                            .font(.system(size: 11, weight: .bold, design: .rounded))
                            .tracking(1.2)
                            .foregroundStyle(TimepayTheme.textSecondary)
                        HStack(alignment: .firstTextBaseline, spacing: 6) {
                            Text("\(savings)")
                                .font(.system(size: 48, weight: .bold, design: .rounded))
                                .foregroundStyle(.white)
                                .contentTransition(.numericText())
                            Text("MIN")
                                .font(.system(size: 14, weight: .bold, design: .rounded))
                                .foregroundStyle(TimepayTheme.accentCyan)
                        }
                        Text("Deine gesparte Zeit.")
                            .font(.system(size: 14, weight: .medium, design: .rounded))
                            .foregroundStyle(TimepayTheme.textSecondary)

                        if goal > 0 {
                            VStack(alignment: .leading, spacing: 6) {
                                HStack {
                                    Text("Sparziel: \(goal) Min")
                                        .font(.system(size: 13, weight: .semibold, design: .rounded))
                                        .foregroundStyle(.white)
                                    Spacer()
                                    Text("\(Int(progress * 100)) %")
                                        .font(.system(size: 13, weight: .bold, design: .rounded))
                                        .foregroundStyle(TimepayTheme.success)
                                }
                                GeometryReader { geo in
                                    ZStack(alignment: .leading) {
                                        Capsule().fill(Color.white.opacity(0.08))
                                        Capsule()
                                            .fill(TimepayTheme.accentGradient)
                                            .frame(width: geo.size.width * progress)
                                    }
                                }
                                .frame(height: 8)
                            }
                            .padding(.top, 4)
                        }
                    }
                }

                HStack(spacing: 12) {
                    Button { showDeposit = true } label: {
                        Text("Einzahlen")
                            .font(.system(size: 15, weight: .bold, design: .rounded))
                            .foregroundStyle(.black)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                            .background(TimepayTheme.accentCyan, in: Capsule())
                    }
                    .buttonStyle(GlassPrimaryButtonStyle())

                    Button { showWithdraw = true } label: {
                        Text("Auszahlen")
                            .font(.system(size: 15, weight: .bold, design: .rounded))
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                            .background(Color.white.opacity(0.12), in: Capsule())
                    }
                    .buttonStyle(GlassPrimaryButtonStyle())
                }

                GlassCard(padding: 14, corner: 20) {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("SPARZIEL")
                            .font(.system(size: 11, weight: .bold, design: .rounded))
                            .tracking(1.1)
                            .foregroundStyle(TimepayTheme.textSecondary)
                        TimeWheels.IntWheel(
                            title: "Sparziel",
                            value: $goalDraft,
                            range: 0...5000,
                            unit: "Min",
                            step: 50,
                            zeroLabel: "kein Ziel"
                        )
                        Button("Ziel speichern") {
                            _ = PaymentService.shared.setSavingsGoal(goalDraft, in: modelContext)
                            PaymentHaptics.soft()
                            toast = goalDraft == 0 ? "Ziel entfernt" : "Ziel \(goalDraft) Min"
                            if goalDraft > 0, savings >= goalDraft {
                                celebrateGoal = true
                            }
                        }
                        .font(.system(size: 14, weight: .semibold, design: .rounded))
                        .foregroundStyle(TimepayTheme.accentCyan)
                    }
                }

                if !history.isEmpty {
                    Text("Verlauf")
                        .font(.system(size: 13, weight: .semibold, design: .rounded))
                        .foregroundStyle(TimepayTheme.textSecondary)
                    ForEach(history, id: \.id) { tx in
                        HStack {
                            Text(tx.note ?? "Umbuchung")
                                .font(.system(size: 14, weight: .medium, design: .rounded))
                                .foregroundStyle(.white)
                            Spacer()
                            Text(tx.createdAt.formatted(date: .abbreviated, time: .shortened))
                                .font(.system(size: 11, weight: .medium, design: .rounded))
                                .foregroundStyle(TimepayTheme.textSecondary)
                        }
                        .padding(.vertical, 6)
                    }
                }

                if !toast.isEmpty {
                    Text(toast)
                        .font(.system(size: 13, weight: .semibold, design: .rounded))
                        .foregroundStyle(TimepayTheme.success)
                }
            }
            .padding(20)
        }
        .background(TimepayTheme.backgroundTop.ignoresSafeArea())
        .preferredColorScheme(.dark)
        .onAppear { goalDraft = goal == 0 ? 300 : goal }
        .sheet(isPresented: $showDeposit) {
            SavingsTransferSheet(mode: .deposit) { msg in
                showDeposit = false
                playTransferSuccess(msg)
                if goal > 0, PaymentService.shared.savingsBalance(in: modelContext) >= goal {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.1) {
                        celebrateGoal = true
                    }
                }
            }
            .presentationDetents([.medium, .large])
        }
        .sheet(isPresented: $showWithdraw) {
            SavingsTransferSheet(mode: .withdraw) { msg in
                showWithdraw = false
                playTransferSuccess(msg)
            }
            .presentationDetents([.large])
        }
        .overlay {
            if transferBurst {
                SavingsTransferBurst(label: transferBurstLabel)
                    .transition(.scale(scale: 0.85).combined(with: .opacity))
            }
            if celebrateGoal {
                VStack(spacing: 10) {
                    Text("Sparziel erreicht")
                        .font(.system(size: 18, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                    Text("\(savings) / \(goal) Min")
                        .foregroundStyle(TimepayTheme.accentCyan)
                }
                .padding(22)
                .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
                .onAppear {
                    PaymentHaptics.success()
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.8) {
                        celebrateGoal = false
                    }
                }
            }
        }
    }

    private func playTransferSuccess(_ message: String) {
        toast = message
        transferBurstLabel = message
        PaymentSoundPlayer.shared.playSuccess()
        PaymentHaptics.success()
        withAnimation(TimepayMotion.snappy) { transferBurst = true }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.35) {
            withAnimation(TimepayMotion.soft) { transferBurst = false }
        }
    }
}

private struct SavingsTransferBurst: View {
    let label: String
    @State private var pulse = false

    var body: some View {
        ZStack {
            Circle()
                .stroke(TimepayTheme.accentCyan.opacity(0.35), lineWidth: 2)
                .frame(width: pulse ? 160 : 72, height: pulse ? 160 : 72)
                .opacity(pulse ? 0 : 0.9)
            VStack(spacing: 8) {
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 36, weight: .bold))
                    .foregroundStyle(TimepayTheme.success)
                    .scaleEffect(pulse ? 1.08 : 0.86)
                Text(label)
                    .font(.system(size: 14, weight: .semibold, design: .rounded))
                    .foregroundStyle(.white)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 20)
            }
            .padding(22)
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        }
        .onAppear {
            withAnimation(.easeOut(duration: 0.85)) { pulse = true }
        }
    }
}

private enum SavingsTransferMode {
    case deposit, withdraw
}

private struct SavingsTransferSheet: View {
    let mode: SavingsTransferMode
    var onDone: (String) -> Void

    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @State private var amount = 10
    @State private var step = 0
    @State private var busy = false
    @State private var error = ""
    @State private var requestId = UUID().uuidString

    private var walletBal: Int { PaymentService.shared.balance(in: modelContext) }
    private var savingsBal: Int { PaymentService.shared.savingsBalance(in: modelContext) }
    private var maxAmount: Int { mode == .deposit ? walletBal : savingsBal }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(mode == .deposit ? "Einzahlen" : "Auszahlen")
                .font(.system(size: 22, weight: .bold, design: .rounded))
                .foregroundStyle(.white)

            if step == 0 {
                TimeWheels.IntWheel(
                    title: "Betrag",
                    value: $amount,
                    range: 1...max(1, maxAmount),
                    unit: "Min"
                )
                .disabled(maxAmount < 1)
                Text(mode == .deposit
                     ? "Hauptkonto \(walletBal) → danach \(walletBal - amount)"
                     : "Sparkonto \(savingsBal) → danach \(savingsBal - amount)")
                    .font(.system(size: 13, weight: .medium, design: .rounded))
                    .foregroundStyle(TimepayTheme.textSecondary)
            } else {
                summaryBlock
            }

            if !error.isEmpty {
                Text(error).foregroundStyle(TimepayTheme.danger).font(.system(size: 13, weight: .semibold, design: .rounded))
            }

            Spacer()

            Button {
                advance()
            } label: {
                Text(buttonTitle)
                    .font(.system(size: 16, weight: .bold, design: .rounded))
                    .foregroundStyle(.black)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .background(canGo ? TimepayTheme.accentCyan : Color.white.opacity(0.25), in: Capsule())
            }
            .buttonStyle(GlassPrimaryButtonStyle())
            .disabled(!canGo || busy)

            Button("Abbrechen") { dismiss() }
                .font(.system(size: 14, weight: .semibold, design: .rounded))
                .foregroundStyle(TimepayTheme.textSecondary)
                .frame(maxWidth: .infinity)
        }
        .padding(22)
        .background(TimepayTheme.backgroundTop.ignoresSafeArea())
        .preferredColorScheme(.dark)
        .onAppear {
            amount = min(10, max(1, maxAmount))
            if maxAmount < 1 { error = "Kein Guthaben" }
        }
    }

    private var summaryBlock: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(mode == .deposit
                 ? "Du zahlst \(amount) Min aufs Sparkonto ein."
                 : "Du möchtest \(amount) Minuten aus deinem Sparkonto entnehmen.")
                .font(.system(size: 15, weight: .semibold, design: .rounded))
                .foregroundStyle(.white)
            if mode == .withdraw {
                Text("Sparkonto jetzt: \(savingsBal) Min")
                Text("Auszahlung: \(amount) Min")
                Text("Danach Sparkonto: \(savingsBal - amount) Min")
                Text("Neues Hauptkonto: \(walletBal + amount) Min")
                    .foregroundStyle(TimepayTheme.accentCyan)
                if step >= 2 {
                    Text("Bist du dir wirklich sicher, dass du deine gesparte Zeit zurück auf dein Hauptkonto übertragen möchtest?")
                        .padding(.top, 8)
                        .foregroundStyle(TimepayTheme.danger.opacity(0.95))
                }
            } else {
                Text("Danach Hauptkonto: \(walletBal - amount) Min · Sparkonto: \(savingsBal + amount) Min")
                    .foregroundStyle(TimepayTheme.textSecondary)
            }
        }
        .font(.system(size: 13, weight: .medium, design: .rounded))
        .foregroundStyle(TimepayTheme.textSecondary)
    }

    private var buttonTitle: String {
        if mode == .deposit {
            return step == 0 ? "Weiter" : "Mit \(BiometricAuth.biometryLabel) einzahlen"
        }
        switch step {
        case 0: return "Weiter"
        case 1: return "Bestätigen"
        case 2: return "Mit \(BiometricAuth.biometryLabel) freigeben"
        default: return "Wirklich auszahlen"
        }
    }

    private var canGo: Bool { maxAmount >= 1 && amount >= 1 && amount <= maxAmount }

    private func advance() {
        if mode == .deposit {
            if step == 0 { step = 1; return }
            commitDeposit()
            return
        }
        // withdraw: 0 amount → 1 confirm → 2 face id → 3 final yes
        if step < 3 {
            if step == 2 {
                Task { await faceThenBump() }
                return
            }
            step += 1
            PaymentHaptics.medium()
            return
        }
        commitWithdraw()
    }

    @MainActor
    private func faceThenBump() async {
        busy = true
        let ok = await BiometricAuth.authorizeSensitive(reason: "Sparkonto-Auszahlung mit \(BiometricAuth.biometryLabel) freigeben")
        busy = false
        guard ok else {
            error = "\(BiometricAuth.biometryLabel) fehlgeschlagen"
            PaymentHaptics.error()
            return
        }
        step = 3
        PaymentHaptics.soft()
    }

    private func commitDeposit() {
        busy = true
        Task {
            let ok = await BiometricAuth.authorizeSensitive(reason: "Sparkonto-Einzahlung bestätigen")
            await MainActor.run {
                guard ok else {
                    error = "Abgebrochen"
                    busy = false
                    PaymentHaptics.error()
                    return
                }
                let result = PaymentService.shared.depositToSavings(amountMinutes: amount, requestId: requestId, in: modelContext)
                busy = false
                if result.success {
                    onDone(result.message)
                } else {
                    error = result.message
                    PaymentHaptics.error()
                }
            }
        }
    }

    private func commitWithdraw() {
        busy = true
        let result = PaymentService.shared.withdrawFromSavings(amountMinutes: amount, requestId: requestId, in: modelContext)
        busy = false
        if result.success {
            onDone(result.message)
        } else {
            error = result.message
            PaymentHaptics.error()
        }
    }
}
