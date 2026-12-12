import SwiftUI
import SwiftData

struct DashboardView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.winterAtmosphere) private var winterAtmosphere
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @EnvironmentObject private var flow: PaymentFlowModel
    @Query(sort: \LedgerTransaction.createdAt, order: .reverse) private var transactions: [LedgerTransaction]
    @State private var showLedger = false
    @State private var showEarnStory = false
    @State private var showCardShop = false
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

    private var streakEnabled: Bool {
        PaymentService.shared.settings(in: modelContext).streakEnabled
    }

    private var streakCount: Int {
        PaymentService.shared.settings(in: modelContext).streakCount
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 22) {
                HStack {
                    HStack(spacing: 8) {
                        Text("TIMEPAY")
                            .font(.system(size: 28, weight: .bold, design: .rounded))
                            .foregroundStyle(.white)
                        if streakEnabled {
                            HStack(spacing: 4) {
                                Image(systemName: "flame.fill")
                                    .font(.system(size: 16, weight: .bold))
                                    .foregroundStyle(
                                        LinearGradient(
                                            colors: [Color.orange, Color.red.opacity(0.9)],
                                            startPoint: .bottom,
                                            endPoint: .top
                                        )
                                    )
                                    .symbolEffect(.pulse, options: .repeating.speed(0.4), isActive: !reduceMotion && streakCount > 0)
                                if streakCount > 0 {
                                    Text("\(streakCount)")
                                        .font(.system(size: 14, weight: .bold, design: .rounded).monospacedDigit())
                                        .foregroundStyle(.orange)
                                }
                            }
                            .accessibilityLabel(streakCount > 0 ? "Streak \(streakCount) Tage" : "Streak")
                        }
                        if winterAtmosphere {
                            Image(systemName: "snowflake")
                                .font(.system(size: 16, weight: .semibold))
                                .foregroundStyle(TimepayTheme.accentCyan)
                                .symbolEffect(.pulse, options: .repeating.speed(0.35), isActive: !reduceMotion)
                                .accessibilityLabel("Winter Edition")
                        }
                    }
                    Spacer()
                    Button {
                        PaymentHaptics.light()
                        showEarnStory = true
                    } label: {
                        Image(systemName: "questionmark")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundStyle(TimepayTheme.accentCyan)
                            .frame(width: 36, height: 36)
                            .background(.ultraThinMaterial, in: Circle())
                            .overlay(Circle().strokeBorder(Color.white.opacity(0.18), lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Wie kann ich Minuten verdienen?")

                    Image(systemName: "faceid")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(TimepayTheme.accentCyan)
                        .padding(10)
                        .background(.ultraThinMaterial, in: Circle())
                        .overlay(Circle().strokeBorder(Color.white.opacity(0.18), lineWidth: 1))
                }

                VirtualTimeCard(
                    balance: balance,
                    cardNumber: cardNumber,
                    skinId: PaymentService.shared.selectedCardId(in: modelContext),
                    onTap: { showCardShop = true }
                )
                    .opacity(appeared ? 1 : 0)
                    .offset(y: appeared ? 0 : 14)
                    .animation(TimepayMotion.soft.delay(0.04), value: appeared)

                ActiveSessionBanner()
                    .animation(TimepayMotion.settle, value: ActiveSessionStore.shared.session?.endDate)

                if let redeemable = ((try? modelContext.fetch(FetchDescriptor<PreBooking>())) ?? [])
                    .first(where: { $0.status == .redeemable }) {
                    GlassCard(padding: 14, corner: 18) {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("PRE-BOOKING einlösbar")
                                .font(.system(size: 12, weight: .bold, design: .rounded))
                                .foregroundStyle(TimepayTheme.accentCyan)
                            Text("\(redeemable.minutesBooked) Min · unter Konto einlösen")
                                .font(.system(size: 15, weight: .semibold, design: .rounded))
                                .foregroundStyle(.white)
                        }
                    }
                }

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
                .offset(y: appeared ? 0 : 10)
                .animation(TimepayMotion.soft.delay(0.1), value: appeared)

                Text("Bezahlen")
                    .font(.system(size: 13, weight: .semibold, design: .rounded))
                    .foregroundStyle(TimepayTheme.textSecondary)

                HStack(spacing: 10) {
                    payChip(1)
                    payChip(5)
                    payChip(10)
                }
                .opacity(appeared ? 1 : 0)
                .offset(y: appeared ? 0 : 12)
                .animation(TimepayMotion.soft.delay(0.16), value: appeared)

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
                                    Text("Kontoauszug")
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
                                            .lineLimit(1)
                                        Spacer(minLength: 8)
                                        Text("\(tx.kindValue == .credit ? "+" : "-")\(tx.amountMinutes)")
                                            .foregroundStyle(tx.kindValue == .credit ? TimepayTheme.success : TimepayTheme.textPrimary)
                                    }
                                    .font(.system(size: 15, weight: .medium, design: .rounded))
                                }
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }
                    .buttonStyle(.plain)
                    .contentShape(Rectangle())
                }
            }
            .padding(.horizontal, 18)
            .padding(.top, 12)
            .padding(.bottom, 88)
        }
        .onAppear {
            ActiveSessionStore.shared.reloadFromDefaults()
            PaymentService.shared.syncSharedBalance(in: modelContext)
            _ = StreakService.evaluateAndCreditIfNeeded(in: modelContext)
            appeared = false
            withAnimation(TimepayMotion.soft) {
                appeared = true
            }
        }
        .fullScreenCover(isPresented: $showLedger) {
            LedgerListView()
        }
        .fullScreenCover(isPresented: $showEarnStory) {
            OnboardingEarnMinutesView()
        }
        .sheet(isPresented: $showCardShop) {
            CardShopSheet()
                .presentationDetents([.large])
        }
    }

    private func previewTitle(_ tx: LedgerTransaction) -> String {
        LedgerLabels.title(for: tx)
    }

    private func payChip(_ minutes: Int) -> some View {
        Button {
            PaymentHaptics.medium()
            PaymentRouter.shared.presentVolumeConfirm(minutes: minutes)
        } label: {
            VStack(spacing: 5) {
                Text("\(minutes)")
                    .font(.system(size: 26, weight: .bold, design: .rounded))
                Text("Min")
                    .font(.system(size: 11, weight: .semibold, design: .rounded))
                    .opacity(0.75)
            }
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 18)
            .modifier(LiquidGlassPanel(corner: 22, interactive: true))
        }
        .buttonStyle(GlassPrimaryButtonStyle())
    }
}
