import SwiftUI
import SwiftData

struct DashboardView: View {
    @Environment(\.modelContext) private var modelContext
    @EnvironmentObject private var flow: PaymentFlowModel
    @Query(sort: \LedgerTransaction.createdAt, order: .reverse) private var transactions: [LedgerTransaction]
    @State private var showLedger = false
    @State private var showWhyStory = false
    @State private var appeared = false

    private var balance: Int {
        PaymentService.shared.balance(in: modelContext)
    }

    private var cardNumber: String {
        PaymentService.shared.cardNumber(in: modelContext)
    }

    private var todaySpent: Int {
        PaymentService.shared.todaySpent(in: modelContext)
    }

    private var dailyLimit: Int {
        PaymentService.shared.settings(in: modelContext).dailyLimitMinutes
    }

    private var dailyRemaining: Int {
        PaymentService.shared.dailyRemaining(in: modelContext)
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 22) {
                HStack {
                    Text("TIMEPAY")
                        .font(.system(size: 28, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                    Spacer()
                    Button {
                        PaymentHaptics.light()
                        showWhyStory = true
                    } label: {
                        Image(systemName: "questionmark")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundStyle(TimepayTheme.accentCyan)
                            .frame(width: 36, height: 36)
                            .background(.ultraThinMaterial, in: Circle())
                            .overlay(Circle().strokeBorder(Color.white.opacity(0.18), lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Warum TIMEPAY?")

                    Image(systemName: "faceid")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(TimepayTheme.accentCyan)
                        .padding(10)
                        .background(.ultraThinMaterial, in: Circle())
                        .overlay(Circle().strokeBorder(Color.white.opacity(0.18), lineWidth: 1))
                }

                VirtualTimeCard(balance: balance, cardNumber: cardNumber)
                    .opacity(appeared ? 1 : 0)
                    .offset(y: appeared ? 0 : 16)
                    .animation(.spring(response: 0.5, dampingFraction: 0.84).delay(0.05), value: appeared)

                ActiveSessionBanner()
                    .animation(.spring(response: 0.45, dampingFraction: 0.82), value: ActiveSessionStore.shared.session?.endDate)

                GlassCard(padding: 14, corner: 20) {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("HEUTE")
                                .font(.system(size: 10, weight: .bold, design: .rounded))
                                .tracking(1.2)
                                .foregroundStyle(TimepayTheme.textSecondary)
                            Text("\(todaySpent) / \(dailyLimit) Min")
                                .font(.system(size: 16, weight: .semibold, design: .rounded))
                                .foregroundStyle(.white)
                                .contentTransition(.numericText())
                        }
                        Spacer()
                        Text("\(dailyRemaining) übrig")
                            .font(.system(size: 13, weight: .semibold, design: .rounded))
                            .foregroundStyle(dailyRemaining == 0 ? TimepayTheme.danger : TimepayTheme.accentCyan)
                            .contentTransition(.numericText())
                    }
                }
                .opacity(appeared ? 1 : 0)
                .offset(y: appeared ? 0 : 12)
                .animation(.spring(response: 0.5, dampingFraction: 0.84).delay(0.12), value: appeared)

                Text("Bezahlen")
                    .font(.system(size: 13, weight: .semibold, design: .rounded))
                    .foregroundStyle(TimepayTheme.textSecondary)

                HStack(spacing: 10) {
                    payChip(1)
                    payChip(5)
                    payChip(10)
                }
                .opacity(appeared ? 1 : 0)
                .offset(y: appeared ? 0 : 14)
                .animation(.spring(response: 0.5, dampingFraction: 0.84).delay(0.18), value: appeared)

                if !transactions.isEmpty {
                    Button {
                        PaymentHaptics.light()
                        showLedger = true
                    } label: {
                        GlassCard {
                            VStack(alignment: .leading, spacing: 12) {
                                HStack {
                                    Text("Zuletzt")
                                        .font(.system(size: 13, weight: .semibold, design: .rounded))
                                        .foregroundStyle(TimepayTheme.textSecondary)
                                    Spacer()
                                    Text("Alle")
                                        .font(.system(size: 12, weight: .semibold, design: .rounded))
                                        .foregroundStyle(TimepayTheme.accentCyan)
                                    Image(systemName: "chevron.right")
                                        .font(.system(size: 11, weight: .bold))
                                        .foregroundStyle(TimepayTheme.accentCyan.opacity(0.8))
                                }
                                ForEach(transactions.prefix(4), id: \.id) { tx in
                                    HStack {
                                        Text(previewTitle(tx))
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
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 22)
            .padding(.top, 12)
            .padding(.bottom, 88)
        }
        .onAppear {
            ActiveSessionStore.shared.reloadFromDefaults()
            PaymentService.shared.syncSharedBalance(in: modelContext)
            appeared = false
            withAnimation(.spring(response: 0.48, dampingFraction: 0.86)) {
                appeared = true
            }
        }
        .fullScreenCover(isPresented: $showLedger) {
            LedgerListView()
        }
        .fullScreenCover(isPresented: $showWhyStory) {
            WhyTimepayStoryView()
        }
    }

    private func previewTitle(_ tx: LedgerTransaction) -> String {
        if (tx.note ?? "").localizedCaseInsensitiveContains("Storno") { return "Storno" }
        return tx.note ?? tx.kind
    }

    private func payChip(_ minutes: Int) -> some View {
        Button {
            PaymentHaptics.medium()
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
                            .fill(TimepayTheme.accentGradient.opacity(0.5))
                    }
                    .overlay {
                        RoundedRectangle(cornerRadius: 22, style: .continuous)
                            .strokeBorder(TimepayTheme.glassStrokeGradient, lineWidth: 1.1)
                    }
            }
            .shadow(color: TimepayTheme.accentBlue.opacity(0.22), radius: 12, y: 6)
        }
        .buttonStyle(GlassPrimaryButtonStyle())
    }
}
