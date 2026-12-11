import SwiftUI
import SwiftData

struct DashboardView: View {
    @Environment(\.modelContext) private var modelContext
    @EnvironmentObject private var flow: PaymentFlowModel
    @Query(sort: \LedgerTransaction.createdAt, order: .reverse) private var transactions: [LedgerTransaction]

    private var balance: Int {
        PaymentService.shared.balance(in: modelContext)
    }

    private var cardNumber: String {
        PaymentService.shared.cardNumber(in: modelContext)
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 24) {
                HStack {
                    Text("TIMEPAY")
                        .font(.system(size: 28, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                    Spacer()
                    Image(systemName: "faceid")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(TimepayTheme.accentCyan)
                        .padding(10)
                        .background(.ultraThinMaterial, in: Circle())
                        .overlay(Circle().strokeBorder(Color.white.opacity(0.18), lineWidth: 1))
                }

                VirtualTimeCard(balance: balance, cardNumber: cardNumber)

                Text("Bezahlen")
                    .font(.system(size: 13, weight: .semibold, design: .rounded))
                    .foregroundStyle(TimepayTheme.textSecondary)

                HStack(spacing: 10) {
                    payChip(1)
                    payChip(5)
                    payChip(10)
                }

                if !transactions.isEmpty {
                    GlassCard {
                        VStack(alignment: .leading, spacing: 12) {
                            Text("Zuletzt")
                                .font(.system(size: 13, weight: .semibold, design: .rounded))
                                .foregroundStyle(TimepayTheme.textSecondary)
                            ForEach(transactions.prefix(4), id: \.id) { tx in
                                HStack {
                                    Text(tx.note ?? tx.kind)
                                        .foregroundStyle(TimepayTheme.textPrimary)
                                    Spacer()
                                    Text("\(tx.kindValue == .credit ? "+" : "-")\(tx.amountMinutes)")
                                        .foregroundStyle(tx.kindValue == .credit ? TimepayTheme.success : TimepayTheme.textPrimary)
                                }
                                .font(.system(size: 15, weight: .medium, design: .rounded))
                            }
                        }
                    }
                }
            }
            .padding(.horizontal, 22)
            .padding(.top, 12)
            .padding(.bottom, 24)
        }
    }

    private func payChip(_ minutes: Int) -> some View {
        Button {
            PaymentHaptics.light()
            PaymentRouter.shared.presentVolumeConfirm(minutes: minutes)
        } label: {
            VStack(spacing: 6) {
                Text("\(minutes)")
                    .font(.system(size: 26, weight: .bold, design: .rounded))
                Text("Min")
                    .font(.system(size: 11, weight: .semibold, design: .rounded))
                    .opacity(0.8)
            }
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 18)
            .background {
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .fill(.ultraThinMaterial)
                    .overlay {
                        RoundedRectangle(cornerRadius: 22, style: .continuous)
                            .fill(TimepayTheme.accentGradient.opacity(0.55))
                    }
                    .overlay {
                        RoundedRectangle(cornerRadius: 22, style: .continuous)
                            .strokeBorder(TimepayTheme.glassStrokeGradient, lineWidth: 1.1)
                    }
            }
            .shadow(color: TimepayTheme.accentBlue.opacity(0.25), radius: 12, y: 6)
        }
        .buttonStyle(GlassPrimaryButtonStyle())
    }
}
