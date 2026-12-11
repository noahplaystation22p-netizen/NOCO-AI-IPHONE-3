import SwiftUI
import SwiftData

struct DashboardView: View {
    @Environment(\.modelContext) private var modelContext
    @EnvironmentObject private var flow: PaymentFlowModel
    @EnvironmentObject private var nfcScanner: CoreNFCPaymentScanner
    @Query(sort: \LedgerTransaction.createdAt, order: .reverse) private var transactions: [LedgerTransaction]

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
            ZStack {
                TimepayTheme.backgroundGradient.ignoresSafeArea()

                ScrollView {
                    VStack(alignment: .leading, spacing: 28) {
                        Text("TIMEPAY")
                            .font(.system(size: 34, weight: .bold, design: .rounded))
                            .foregroundStyle(TimepayTheme.textPrimary)

                        VStack(alignment: .leading, spacing: 8) {
                            Text("Zeitguthaben")
                                .font(.system(size: 14, weight: .medium, design: .rounded))
                                .foregroundStyle(TimepayTheme.textSecondary)
                            Text("\(balance)")
                                .font(.system(size: 64, weight: .bold, design: .rounded))
                                .foregroundStyle(TimepayTheme.accentGradient)
                            Text("Minuten")
                                .font(.system(size: 18, weight: .medium, design: .rounded))
                                .foregroundStyle(TimepayTheme.textSecondary)
                        }
                        .padding(.vertical, 8)

                        HStack {
                            metric(title: "Heute verbraucht", value: "\(todaySpent) Min")
                            Spacer()
                            metric(title: "Schnellbetrag", value: "\(PaymentService.shared.settings(in: modelContext).defaultPayMinutes) Min")
                        }

                        Button {
                            startManualPay()
                        } label: {
                            Label("NFC-Zahlung starten", systemImage: "wave.3.right.circle.fill")
                                .font(.system(size: 17, weight: .semibold, design: .rounded))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 16)
                                .background(TimepayTheme.accentGradient)
                                .foregroundStyle(.white)
                                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                        }

                        VStack(alignment: .leading, spacing: 12) {
                            Text("Letzte Transaktionen")
                                .font(.system(size: 16, weight: .semibold, design: .rounded))
                                .foregroundStyle(TimepayTheme.textPrimary)

                            if transactions.isEmpty {
                                Text("Noch keine Buchungen")
                                    .foregroundStyle(TimepayTheme.textSecondary)
                            } else {
                                ForEach(transactions.prefix(8), id: \.id) { tx in
                                    transactionRow(tx)
                                }
                            }
                        }
                    }
                    .padding(24)
                }
            }
            .toolbar(.hidden, for: .navigationBar)
        }
    }

    private func metric(title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.system(size: 12, weight: .medium, design: .rounded))
                .foregroundStyle(TimepayTheme.textSecondary)
            Text(value)
                .font(.system(size: 20, weight: .semibold, design: .rounded))
                .foregroundStyle(TimepayTheme.textPrimary)
        }
    }

    private func transactionRow(_ tx: LedgerTransaction) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(tx.note ?? tx.kindValue.rawValue)
                    .foregroundStyle(TimepayTheme.textPrimary)
                Text(tx.createdAt.formatted(date: .omitted, time: .shortened))
                    .font(.caption)
                    .foregroundStyle(TimepayTheme.textSecondary)
            }
            Spacer()
            Text("\(tx.kindValue == .credit ? "+" : "-")\(tx.amountMinutes) Min")
                .foregroundStyle(tx.kindValue == .credit ? TimepayTheme.success : TimepayTheme.textPrimary)
        }
        .padding(.vertical, 6)
    }

    private func startManualPay() {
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
