import SwiftUI
import SwiftData

struct DashboardView: View {
    @Environment(\.modelContext) private var modelContext
    @EnvironmentObject private var flow: PaymentFlowModel
    @Query(sort: \LedgerTransaction.createdAt, order: .reverse) private var transactions: [LedgerTransaction]

    private var balance: Int {
        PaymentService.shared.balance(in: modelContext)
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 28) {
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

                VirtualTimeCard(balance: balance)

                Button {
                    PaymentHaptics.light()
                    PaymentRouter.shared.presentVolumeConfirm(
                        minutes: PaymentService.shared.settings(in: modelContext).defaultPayMinutes
                    )
                } label: {
                    HStack {
                        Image(systemName: "wave.3.right")
                        Text("1 Minute bezahlen")
                            .font(.system(size: 17, weight: .bold, design: .rounded))
                        Spacer()
                    }
                    .foregroundStyle(.white)
                    .padding(.horizontal, 20)
                    .padding(.vertical, 18)
                    .background {
                        Capsule(style: .continuous)
                            .fill(.ultraThinMaterial)
                            .overlay {
                                Capsule(style: .continuous).fill(TimepayTheme.accentGradient.opacity(0.85))
                            }
                            .overlay {
                                Capsule(style: .continuous)
                                    .strokeBorder(TimepayTheme.glassStrokeGradient, lineWidth: 1.1)
                            }
                    }
                    .shadow(color: TimepayTheme.accentBlue.opacity(0.35), radius: 16, y: 8)
                }
                .buttonStyle(GlassPrimaryButtonStyle())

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
}
