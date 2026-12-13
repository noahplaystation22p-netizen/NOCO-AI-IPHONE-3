import SwiftUI
import SwiftData

struct DashboardView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.winterAtmosphere) private var winterAtmosphere
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @EnvironmentObject private var flow: PaymentFlowModel
    @Query(sort: \LedgerTransaction.createdAt, order: .reverse) private var transactions: [LedgerTransaction]
    @State private var showLedger = false
    @State private var showLearnHub = false
    @State private var showCardShop = false
    @State private var showFreeze = false
    @State private var showDonate = false
    @State private var showStreakMenu = false
    @State private var appeared = false
    @State private var streakHoldExpand = false
    @State private var streakCelebrate = false
    @State private var lastSeenStreak = 0
    @State private var toast = ""
    @State private var toastVisible = false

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
                            streakFlame
                        }
                    }
                    Spacer()
                    headerIconButton("questionmark", label: "TIMEPAY kennenlernen") {
                        showLearnHub = true
                    }
                    headerIconButton("snowflake", label: "Konto einfrieren") {
                        showFreeze = true
                    }
                    headerIconButton("heart.fill", label: "Spenden") {
                        showDonate = true
                    }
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

                if let debt = CreditService.openDebt(in: modelContext) {
                    GlassCard(padding: 14, corner: 18) {
                        HStack {
                            VStack(alignment: .leading, spacing: 4) {
                                Text("Offener Kredit")
                                    .font(.system(size: 13, weight: .bold, design: .rounded))
                                    .foregroundStyle(Color.orange)
                                Text("Noch \(debt.repay) Min zurück")
                                    .font(.system(size: 14, weight: .medium, design: .rounded))
                                    .foregroundStyle(.white)
                            }
                            Spacer()
                            Image(systemName: "banknote")
                                .foregroundStyle(TimepayTheme.accentCyan)
                        }
                    }
                }

                ActiveSessionBanner(onStornoFeedback: { text, ok in
                    flash(text, success: ok)
                })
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

                // Entire card opens ledger — not only the header label.
                Button {
                    PaymentHaptics.light()
                    showLedger = true
                } label: {
                    GlassCard {
                        VStack(alignment: .leading, spacing: 12) {
                            HStack {
                                Text(transactions.isEmpty ? "Kontoauszug" : "Zuletzt")
                                    .font(.system(size: 13, weight: .semibold, design: .rounded))
                                    .foregroundStyle(TimepayTheme.textSecondary)
                                Spacer()
                                Text("Öffnen")
                                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                                    .foregroundStyle(TimepayTheme.accentCyan)
                                Image(systemName: "chevron.right")
                                    .font(.system(size: 11, weight: .bold))
                                    .foregroundStyle(TimepayTheme.accentCyan.opacity(0.8))
                            }
                            if transactions.isEmpty {
                                Text("Noch keine Buchungen — tippen zum Öffnen")
                                    .font(.system(size: 14, weight: .medium, design: .rounded))
                                    .foregroundStyle(TimepayTheme.textSecondary)
                            } else {
                                ForEach(transactions.prefix(4), id: \.id) { tx in
                                    HStack {
                                        Text(LedgerLabels.title(for: tx))
                                            .foregroundStyle(TimepayTheme.textPrimary)
                                            .lineLimit(1)
                                        Spacer(minLength: 8)
                                        Text("\(tx.kindValue == .credit ? "+" : "-")\(tx.amountMinutes)")
                                            .foregroundStyle(tx.kindValue == .credit ? TimepayTheme.success : TimepayTheme.textPrimary)
                                    }
                                    .font(.system(size: 15, weight: .medium, design: .rounded))
                                    .allowsHitTesting(false)
                                }
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .contentShape(Rectangle())
                    }
                }
                .buttonStyle(.plain)
                .contentShape(Rectangle())
            }
            .padding(.horizontal, 18)
            .padding(.top, 12)
            .padding(.bottom, 88)
        }
        .overlay(alignment: .top) {
            if toastVisible {
                Text(toast)
                    .font(.system(size: 13, weight: .semibold, design: .rounded))
                    .foregroundStyle(.black)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .background(TimepayTheme.success.opacity(0.95), in: Capsule())
                    .padding(.top, 8)
                    .transition(.move(edge: .top).combined(with: .opacity))
            }
            if streakCelebrate {
                streakBurst
                    .transition(.opacity)
                    .allowsHitTesting(false)
            }
        }
        .onAppear {
            ActiveSessionStore.shared.reloadFromDefaults()
            PaymentService.shared.syncSharedBalance(in: modelContext)
            _ = CreditService.collectAvailable(in: modelContext)
            let before = streakCount
            _ = StreakService.evaluateAndCreditIfNeeded(in: modelContext)
            let after = PaymentService.shared.settings(in: modelContext).streakCount
            lastSeenStreak = UserDefaults.standard.integer(forKey: "timepay.streak.seen")
            if after > lastSeenStreak, after > 0 {
                UserDefaults.standard.set(after, forKey: "timepay.streak.seen")
                celebrateStreak()
            } else if after != before, after > 0, after > lastSeenStreak {
                UserDefaults.standard.set(after, forKey: "timepay.streak.seen")
                celebrateStreak()
            }
            appeared = false
            withAnimation(TimepayMotion.soft) {
                appeared = true
            }
        }
        .fullScreenCover(isPresented: $showLedger) {
            LedgerListView()
        }
        .sheet(isPresented: $showLearnHub) {
            OnboardingHubView()
                .presentationDetents([.large])
        }
        .sheet(isPresented: $showCardShop) {
            CardShopSheet()
                .presentationDetents([.large])
        }
        .sheet(isPresented: $showFreeze) {
            AccountFreezeGateSheet(onStarted: {
                showFreeze = false
                flash("Konto eingefroren", success: true)
            })
            .presentationDetents([.large])
        }
        .sheet(isPresented: $showDonate) {
            DonateView()
                .presentationDetents([.medium, .large])
        }
        .sheet(isPresented: $showStreakMenu) {
            StreakDetailSheet()
                .presentationDetents([.medium])
                .presentationDragIndicator(.visible)
        }
    }

    private var streakFlame: some View {
        ZStack {
            Image(systemName: "flame.fill")
                .font(.system(size: streakHoldExpand ? 34 : 26, weight: .bold))
                .foregroundStyle(
                    LinearGradient(
                        colors: [Color.orange, Color.red.opacity(0.9)],
                        startPoint: .bottom,
                        endPoint: .top
                    )
                )
                .symbolEffect(.pulse, options: .repeating.speed(0.4), isActive: !reduceMotion && streakCount > 0)
                .scaleEffect(streakCelebrate ? 1.25 : 1)

            Text("\(max(streakCount, 0))")
                .font(.system(size: streakHoldExpand ? 14 : 11, weight: .heavy, design: .rounded).monospacedDigit())
                .foregroundStyle(.white)
                .shadow(color: .black.opacity(0.45), radius: 1, y: 1)
                .offset(y: streakHoldExpand ? 2 : 3)
                .scaleEffect(streakHoldExpand ? 1.15 : 1)
        }
        .frame(width: streakHoldExpand ? 44 : 36, height: streakHoldExpand ? 44 : 36)
        .contentShape(Rectangle())
        .onTapGesture {
            PaymentHaptics.light()
            showStreakMenu = true
        }
        .onLongPressGesture(minimumDuration: 0.35, pressing: { pressing in
            withAnimation(TimepayMotion.press) { streakHoldExpand = pressing }
            if pressing { PaymentHaptics.holdStart() }
        }, perform: {
            withAnimation(TimepayMotion.settle) { streakHoldExpand = false }
        })
        .accessibilityLabel(streakCount > 0 ? "Streak \(streakCount) Tage" : "Streak")
        .accessibilityHint("Tippen für Details, halten zum Vergrößern")
    }

    private var streakBurst: some View {
        VStack {
            Spacer().frame(height: 56)
            HStack(spacing: 8) {
                Image(systemName: "flame.fill")
                    .foregroundStyle(.orange)
                Text("Streak \(streakCount)")
                    .font(.system(size: 15, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .background(.ultraThinMaterial, in: Capsule())
            .overlay(Capsule().strokeBorder(Color.orange.opacity(0.5), lineWidth: 1))
            Spacer()
        }
    }

    private func headerIconButton(_ system: String, label: String, action: @escaping () -> Void) -> some View {
        Button {
            PaymentHaptics.light()
            action()
        } label: {
            Image(systemName: system)
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(TimepayTheme.accentCyan)
                .frame(width: 36, height: 36)
                .background(.ultraThinMaterial, in: Circle())
                .overlay(Circle().strokeBorder(Color.white.opacity(0.18), lineWidth: 1))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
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

    private func celebrateStreak() {
        guard !reduceMotion else { return }
        PaymentHaptics.successCascade()
        withAnimation(TimepayMotion.bloom) { streakCelebrate = true }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.6) {
            withAnimation { streakCelebrate = false }
        }
    }

    private func flash(_ text: String, success: Bool) {
        toast = text
        withAnimation(TimepayMotion.snappy) { toastVisible = true }
        if success { PaymentHaptics.success() } else { PaymentHaptics.warning() }
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.2) {
            withAnimation { toastVisible = false }
        }
    }
}

private struct StreakDetailSheet: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    private var streak: Int {
        PaymentService.shared.settings(in: modelContext).streakCount
    }

    private var openRequired: Int {
        let day = QuestDay.key(in: modelContext)
        let goals = (try? modelContext.fetch(FetchDescriptor<DailyGoal>())) ?? []
        let groups = (try? modelContext.fetch(FetchDescriptor<GoalGroup>())) ?? []
        let active = Set(groups.filter { $0.isActive() }.map(\.id))
        return goals.filter { goal in
            guard goal.isEnabled, active.contains(goal.groupId), !goal.isOptional else { return false }
            return !QuestRewardEngine.shared.isGoalDone(goal.id, dayKey: day, in: modelContext)
        }.count
    }

    private var openMustDo: Int {
        QuestPaymentGate.pendingMustDo(in: modelContext).count
    }

    var body: some View {
        ZStack {
            LiquidGlassBackground()
            VStack(alignment: .leading, spacing: 18) {
                HStack {
                    Image(systemName: "flame.fill")
                        .font(.system(size: 28, weight: .bold))
                        .foregroundStyle(
                            LinearGradient(colors: [.orange, .red.opacity(0.9)], startPoint: .bottom, endPoint: .top)
                        )
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Streak \(streak)")
                            .font(.system(size: 24, weight: .bold, design: .rounded))
                            .foregroundStyle(.white)
                        Text("Tage in Folge alle Pflicht-Quests")
                            .font(.system(size: 13, weight: .medium, design: .rounded))
                            .foregroundStyle(TimepayTheme.textSecondary)
                    }
                    Spacer()
                }

                GlassCard(padding: 14, corner: 18) {
                    VStack(alignment: .leading, spacing: 10) {
                        statRow("Offene Pflicht-Quests", "\(openRequired)")
                        statRow("Unbedingt (Pay-Gate)", "\(openMustDo)")
                        statRow("Streak-Tage", "\(streak)")
                    }
                }

                Text("Tippe die Flamme für dieses Menü. Halte sie gedrückt, um die Zahl zu vergrößern.")
                    .font(.system(size: 12, weight: .medium, design: .rounded))
                    .foregroundStyle(TimepayTheme.textSecondary)

                Spacer()
                Button("Schließen") { dismiss() }
                    .font(.system(size: 16, weight: .semibold, design: .rounded))
                    .foregroundStyle(TimepayTheme.accentCyan)
                    .frame(maxWidth: .infinity)
            }
            .padding(22)
        }
        .preferredColorScheme(.dark)
    }

    private func statRow(_ title: String, _ value: String) -> some View {
        HStack {
            Text(title).foregroundStyle(TimepayTheme.textSecondary)
            Spacer()
            Text(value)
                .font(.system(size: 16, weight: .bold, design: .rounded).monospacedDigit())
                .foregroundStyle(.white)
        }
        .font(.system(size: 14, weight: .medium, design: .rounded))
    }
}
