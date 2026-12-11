import SwiftUI
import SwiftData

struct DashboardView: View {
    @Environment(\.modelContext) private var modelContext
    @EnvironmentObject private var flow: PaymentFlowModel
    @EnvironmentObject private var nfcScanner: CoreNFCPaymentScanner
    @Query(sort: \LedgerTransaction.createdAt, order: .reverse) private var transactions: [LedgerTransaction]
    @State private var authFailed = false
    @State private var heroPulse = false

    private var balance: Int {
        PaymentService.shared.balance(in: modelContext)
    }

    private var todaySpent: Int {
        let start = Calendar.current.startOfDay(for: Date())
        return transactions
            .filter { $0.kindValue == .debit && $0.statusValue == .posted && $0.createdAt >= start }
            .reduce(0) { $0 + $1.amountMinutes }
    }

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 20) {
                    header

                    balanceHero

                    HStack(spacing: 12) {
                        GlassCard(padding: 16, corner: 22) {
                            metric(title: "Heute", value: "\(todaySpent) Min")
                        }
                        GlassCard(padding: 16, corner: 22) {
                            metric(
                                title: "Standard",
                                value: "\(PaymentService.shared.settings(in: modelContext).defaultPayMinutes) Min"
                            )
                        }
                    }

                    minuteChips

                    payButton

                    if authFailed {
                        Text("Authentifizierung abgebrochen")
                            .font(.caption.weight(.medium))
                            .foregroundStyle(TimepayTheme.danger)
                            .padding(.horizontal, 4)
                    }

                    transactionsCard
                }
                .padding(.horizontal, 18)
                .padding(.top, 8)
                .padding(.bottom, 28)
            }
            .toolbar(.hidden, for: .navigationBar)
        }
    }

    private var header: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 4) {
                Text("TIMEPAY")
                    .font(.system(size: 34, weight: .bold, design: .rounded))
                    .foregroundStyle(
                        LinearGradient(
                            colors: [.white, TimepayTheme.accentBlueSoft],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                Text("Kontaktlos · Zeitkonto")
                    .font(.system(size: 13, weight: .medium, design: .rounded))
                    .foregroundStyle(TimepayTheme.textSecondary)
            }
            Spacer()
            ZStack {
                Circle()
                    .fill(.ultraThinMaterial)
                    .frame(width: 46, height: 46)
                Circle()
                    .strokeBorder(TimepayTheme.glassStrokeGradient, lineWidth: 1)
                    .frame(width: 46, height: 46)
                Image(systemName: "faceid")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(TimepayTheme.accentCyan)
            }
            .shadow(color: TimepayTheme.accentBlue.opacity(0.35), radius: 12, y: 4)
        }
    }

    private var balanceHero: some View {
        GlassCard(padding: 22, corner: 32) {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("Zeitguthaben")
                        .font(.system(size: 13, weight: .semibold, design: .rounded))
                        .foregroundStyle(TimepayTheme.textSecondary)
                    Spacer()
                    Image(systemName: "sparkles")
                        .foregroundStyle(TimepayTheme.accentCyan.opacity(0.8))
                }

                HStack(alignment: .lastTextBaseline, spacing: 8) {
                    Text("\(balance)")
                        .font(.system(size: 72, weight: .bold, design: .rounded))
                        .foregroundStyle(TimepayTheme.accentGradient)
                        .shadow(color: TimepayTheme.accentBlue.opacity(heroPulse ? 0.55 : 0.25), radius: heroPulse ? 18 : 8)
                        .animation(.easeInOut(duration: 1.8).repeatForever(autoreverses: true), value: heroPulse)
                    Text("Min")
                        .font(.system(size: 22, weight: .semibold, design: .rounded))
                        .foregroundStyle(TimepayTheme.textSecondary)
                        .padding(.bottom, 10)
                }
            }
        }
        .onAppear { heroPulse = true }
    }

    private var minuteChips: some View {
        let options = [1, 2, 3, 5, 10]
        let current = PaymentService.shared.settings(in: modelContext).defaultPayMinutes
        return ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(options, id: \.self) { minutes in
                    Button {
                        let s = PaymentService.shared.settings(in: modelContext)
                        s.defaultPayMinutes = minutes
                        try? modelContext.save()
                    } label: {
                        Text("\(minutes) Min")
                            .font(.system(size: 14, weight: .semibold, design: .rounded))
                            .padding(.horizontal, 14)
                            .padding(.vertical, 10)
                            .background {
                                Capsule(style: .continuous)
                                    .fill(current == minutes ? AnyShapeStyle(TimepayTheme.accentGradient) : AnyShapeStyle(.ultraThinMaterial))
                                    .overlay {
                                        Capsule(style: .continuous)
                                            .strokeBorder(Color.white.opacity(0.2), lineWidth: 1)
                                    }
                            }
                            .foregroundStyle(.white)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var payButton: some View {
        Button {
            Task { await startManualPay() }
        } label: {
            ZStack {
                RoundedRectangle(cornerRadius: 26, style: .continuous)
                    .fill(TimepayTheme.accentGradient)
                    .overlay {
                        RoundedRectangle(cornerRadius: 26, style: .continuous)
                            .strokeBorder(Color.white.opacity(0.28), lineWidth: 1)
                    }
                    .shadow(color: TimepayTheme.accentBlue.opacity(0.55), radius: 22, y: 10)

                HStack(spacing: 14) {
                    ZStack {
                        Circle()
                            .fill(Color.white.opacity(0.18))
                            .frame(width: 44, height: 44)
                        Image(systemName: "wave.3.right")
                            .font(.system(size: 18, weight: .bold))
                    }
                    VStack(alignment: .leading, spacing: 3) {
                        Text("NFC-Zahlung")
                            .font(.system(size: 18, weight: .bold, design: .rounded))
                        Text("\(BiometricAuth.biometryLabel) · Pay")
                            .font(.system(size: 12, weight: .medium, design: .rounded))
                            .opacity(0.88)
                    }
                    Spacer()
                    Image(systemName: "faceid")
                        .font(.system(size: 20, weight: .semibold))
                }
                .foregroundStyle(.white)
                .padding(.horizontal, 18)
                .padding(.vertical, 16)
            }
        }
        .buttonStyle(GlassPrimaryButtonStyle())
    }

    private var transactionsCard: some View {
        GlassCard(padding: 18, corner: 26) {
            VStack(alignment: .leading, spacing: 14) {
                Text("Letzte Transaktionen")
                    .font(.system(size: 16, weight: .semibold, design: .rounded))
                    .foregroundStyle(TimepayTheme.textPrimary)

                if transactions.isEmpty {
                    Text("Noch keine Buchungen")
                        .foregroundStyle(TimepayTheme.textSecondary)
                } else {
                    ForEach(transactions.prefix(8), id: \.id) { tx in
                        transactionRow(tx)
                        if tx.id != transactions.prefix(8).last?.id {
                            Divider().overlay(Color.white.opacity(0.1))
                        }
                    }
                }
            }
        }
    }

    private func metric(title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.system(size: 12, weight: .medium, design: .rounded))
                .foregroundStyle(TimepayTheme.textSecondary)
            Text(value)
                .font(.system(size: 22, weight: .bold, design: .rounded))
                .foregroundStyle(TimepayTheme.textPrimary)
        }
    }

    private func transactionRow(_ tx: LedgerTransaction) -> some View {
        HStack {
            ZStack {
                Circle()
                    .fill(Color.white.opacity(0.08))
                    .frame(width: 34, height: 34)
                Image(systemName: tx.kindValue == .credit ? "arrow.down.left" : "arrow.up.right")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(tx.kindValue == .credit ? TimepayTheme.success : TimepayTheme.accentBlueSoft)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(tx.note ?? tx.kindValue.rawValue)
                    .foregroundStyle(TimepayTheme.textPrimary)
                Text(tx.createdAt.formatted(date: .omitted, time: .shortened))
                    .font(.caption)
                    .foregroundStyle(TimepayTheme.textSecondary)
            }
            Spacer()
            Text("\(tx.kindValue == .credit ? "+" : "-")\(tx.amountMinutes)")
                .font(.system(size: 16, weight: .semibold, design: .rounded))
                .foregroundStyle(tx.kindValue == .credit ? TimepayTheme.success : TimepayTheme.textPrimary)
        }
        .padding(.vertical, 2)
    }

    @MainActor
    private func startManualPay() async {
        authFailed = false
        let ok = await BiometricAuth.authorizePayment()
        guard ok else {
            authFailed = true
            return
        }

        let amount = PaymentService.shared.settings(in: modelContext).defaultPayMinutes
        if nfcScanner.readingAvailable {
            nfcScanner.delegate = NFCBridge.shared
            NFCBridge.shared.attach(flow: flow, context: modelContext)
            nfcScanner.startScan(defaultAmountMinutes: amount)
        } else {
            let request = PaymentRequest(
                amountMinutes: amount,
                tagId: nil,
                requestId: UUID().uuidString,
                source: .manual
            )
            flow.runPayment(request: request, context: modelContext, openUnlockShortcut: true)
        }
    }
}
