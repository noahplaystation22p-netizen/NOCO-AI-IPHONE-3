import SwiftUI
import SwiftData

struct DashboardView: View {
    @Environment(\.modelContext) private var modelContext
    @EnvironmentObject private var flow: PaymentFlowModel
    @EnvironmentObject private var nfcScanner: CoreNFCPaymentScanner
    @Query(sort: \LedgerTransaction.createdAt, order: .reverse) private var transactions: [LedgerTransaction]
    @State private var authFailed = false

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
                VStack(alignment: .leading, spacing: 22) {
                    header

                    AnimatedBalanceHero(balance: balance)

                    Text("Heute \(todaySpent) Min verbraucht")
                        .font(.system(size: 14, weight: .medium, design: .rounded))
                        .foregroundStyle(TimepayTheme.textSecondary)

                    minuteChips

                    payButton

                    nfcHint

                    if authFailed {
                        Text("Authentifizierung abgebrochen")
                            .font(.caption.weight(.medium))
                            .foregroundStyle(TimepayTheme.danger)
                    }

                    if !transactions.isEmpty {
                        VStack(alignment: .leading, spacing: 12) {
                            Text("Verlauf")
                                .font(.system(size: 15, weight: .semibold, design: .rounded))
                                .foregroundStyle(TimepayTheme.textSecondary)
                            ForEach(transactions.prefix(6), id: \.id) { tx in
                                transactionRow(tx)
                            }
                        }
                        .padding(.top, 8)
                    }
                }
                .padding(.horizontal, 22)
                .padding(.top, 10)
                .padding(.bottom, 32)
            }
            .toolbar(.hidden, for: .navigationBar)
        }
    }

    private var header: some View {
        HStack {
            Text("TIMEPAY")
                .font(.system(size: 28, weight: .bold, design: .rounded))
                .foregroundStyle(.white)
            Spacer()
            Image(systemName: "faceid")
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(TimepayTheme.accentCyan)
        }
    }

    private var minuteChips: some View {
        let options = [1, 2, 3, 5, 10]
        let current = PaymentService.shared.settings(in: modelContext).defaultPayMinutes
        return HStack(spacing: 8) {
            ForEach(options, id: \.self) { minutes in
                Button {
                    let s = PaymentService.shared.settings(in: modelContext)
                    s.defaultPayMinutes = minutes
                    try? modelContext.save()
                } label: {
                    Text("\(minutes)")
                        .font(.system(size: 15, weight: .bold, design: .rounded))
                        .frame(width: 44, height: 44)
                        .background {
                            Circle()
                                .fill(current == minutes ? AnyShapeStyle(TimepayTheme.accentGradient) : AnyShapeStyle(Color.white.opacity(0.08)))
                        }
                        .foregroundStyle(.white)
                }
                .buttonStyle(.plain)
            }
            Text("Min")
                .font(.system(size: 14, weight: .medium, design: .rounded))
                .foregroundStyle(TimepayTheme.textSecondary)
        }
    }

    private var payButton: some View {
        Button {
            Task { await startManualPay() }
        } label: {
            HStack {
                Image(systemName: "wave.3.right")
                    .font(.system(size: 18, weight: .bold))
                Text("Mit NFC zahlen")
                    .font(.system(size: 17, weight: .bold, design: .rounded))
                Spacer()
                Text("\(PaymentService.shared.settings(in: modelContext).defaultPayMinutes) Min")
                    .font(.system(size: 14, weight: .semibold, design: .rounded))
                    .opacity(0.9)
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 20)
            .padding(.vertical, 18)
            .background(TimepayTheme.accentGradient, in: Capsule(style: .continuous))
            .shadow(color: TimepayTheme.accentBlue.opacity(0.45), radius: 18, y: 8)
        }
        .buttonStyle(GlassPrimaryButtonStyle())
    }

    private var nfcHint: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("So zahlst du per NFC")
                .font(.system(size: 14, weight: .semibold, design: .rounded))
                .foregroundStyle(TimepayTheme.textPrimary)
            Text("1. Tab „NFC“ öffnen und die 3 Schritte lesen.\n2. In Kurzbefehle: Automation → NFC → TIMEPAY „Bezahlen und entsperren“.\n3. iPhone an den Tag halten — fertig.")
                .font(.system(size: 13, weight: .regular, design: .rounded))
                .foregroundStyle(TimepayTheme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.top, 4)
    }

    private func transactionRow(_ tx: LedgerTransaction) -> some View {
        HStack {
            Text(tx.note ?? tx.kind)
                .foregroundStyle(TimepayTheme.textPrimary)
            Spacer()
            Text("\(tx.kindValue == .credit ? "+" : "-")\(tx.amountMinutes)")
                .foregroundStyle(tx.kindValue == .credit ? TimepayTheme.success : TimepayTheme.textPrimary)
        }
        .font(.system(size: 15, weight: .medium, design: .rounded))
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
            // without-nfc IPA: play payment + unlock; physical NFC is via Shortcuts automation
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
