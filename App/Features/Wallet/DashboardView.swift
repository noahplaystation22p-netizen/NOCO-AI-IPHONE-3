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
                    HStack(alignment: .firstTextBaseline) {
                        Text("TIMEPAY")
                            .font(.system(size: 32, weight: .bold, design: .rounded))
                            .foregroundStyle(TimepayTheme.textPrimary)
                        Spacer()
                        Image(systemName: "faceid")
                            .font(.system(size: 18, weight: .semibold))
                            .foregroundStyle(TimepayTheme.accentBlueSoft)
                            .padding(10)
                            .background(.ultraThinMaterial, in: Circle())
                    }

                    GlassCard {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Zeitguthaben")
                                .font(.system(size: 13, weight: .medium, design: .rounded))
                                .foregroundStyle(TimepayTheme.textSecondary)
                            Text("\(balance)")
                                .font(.system(size: 64, weight: .bold, design: .rounded))
                                .foregroundStyle(TimepayTheme.accentGradient)
                            Text("Minuten")
                                .font(.system(size: 17, weight: .medium, design: .rounded))
                                .foregroundStyle(TimepayTheme.textSecondary)
                        }
                    }

                    HStack(spacing: 12) {
                        GlassCard(padding: 14) {
                            metric(title: "Heute", value: "\(todaySpent) Min")
                        }
                        GlassCard(padding: 14) {
                            metric(
                                title: "Schnellbetrag",
                                value: "\(PaymentService.shared.settings(in: modelContext).defaultPayMinutes) Min"
                            )
                        }
                    }

                    Button {
                        Task { await startManualPay() }
                    } label: {
                        HStack(spacing: 10) {
                            Image(systemName: "wave.3.right.circle.fill")
                                .font(.system(size: 22))
                            VStack(alignment: .leading, spacing: 2) {
                                Text("NFC-Zahlung")
                                    .font(.system(size: 17, weight: .semibold, design: .rounded))
                                Text("\(BiometricAuth.biometryLabel) · Apple Pay Sound")
                                    .font(.system(size: 12, weight: .medium, design: .rounded))
                                    .opacity(0.85)
                            }
                            Spacer()
                            Image(systemName: "faceid")
                                .font(.system(size: 18, weight: .semibold))
                        }
                        .foregroundStyle(.white)
                        .padding(.horizontal, 18)
                        .padding(.vertical, 16)
                        .background(TimepayTheme.accentGradient, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
                        .shadow(color: TimepayTheme.accentBlue.opacity(0.45), radius: 18, y: 8)
                    }
                    .buttonStyle(.plain)

                    if authFailed {
                        Text("Authentifizierung abgebrochen")
                            .font(.caption)
                            .foregroundStyle(TimepayTheme.danger)
                    }

                    GlassCard {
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
                                        Divider().overlay(Color.white.opacity(0.08))
                                    }
                                }
                            }
                        }
                    }
                }
                .padding(.horizontal, 20)
                .padding(.top, 12)
                .padding(.bottom, 24)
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
        .padding(.vertical, 4)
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
