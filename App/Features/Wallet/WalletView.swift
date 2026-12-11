import SwiftUI
import SwiftData

struct WalletView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \LedgerTransaction.createdAt, order: .reverse) private var transactions: [LedgerTransaction]
    @State private var creditAmount = 15

    private var balance: Int {
        PaymentService.shared.balance(in: modelContext)
    }

    var body: some View {
        NavigationStack {
            ZStack {
                TimepayTheme.backgroundGradient.ignoresSafeArea()
                List {
                    Section {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("Guthaben")
                                .foregroundStyle(TimepayTheme.textSecondary)
                            Text("\(balance) Min")
                                .font(.system(size: 36, weight: .bold, design: .rounded))
                                .foregroundStyle(TimepayTheme.textPrimary)
                        }
                        .listRowBackground(Color.white.opacity(0.06))
                    }

                    Section("Aufstocken") {
                        Stepper("Betrag: \(creditAmount) Min", value: $creditAmount, in: 5...120, step: 5)
                        Button("Guthaben hinzufügen") {
                            _ = PaymentService.shared.credit(
                                amountMinutes: creditAmount,
                                note: "Manuelle Aufstockung",
                                in: modelContext
                            )
                        }
                    }

                    Section("Verlauf") {
                        ForEach(transactions, id: \.id) { tx in
                            HStack {
                                VStack(alignment: .leading) {
                                    Text(tx.note ?? tx.kind)
                                    Text(tx.status)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                                Text("\(tx.kindValue == .credit ? "+" : "-")\(tx.amountMinutes)")
                            }
                        }
                    }
                }
                .scrollContentBackground(.hidden)
                .navigationTitle("Wallet")
            }
        }
    }
}
