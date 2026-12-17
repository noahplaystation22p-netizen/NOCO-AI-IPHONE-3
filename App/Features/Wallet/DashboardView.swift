import SwiftUI
import SwiftData

struct DashboardView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.winterAtmosphere) private var winterAtmosphere
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @EnvironmentObject private var flow: PaymentFlowModel
    @ObservedObject private var paymentRouter = PaymentRouter.shared
    @Query private var settingsRows: [AppSettings]
    @State private var homeRefreshToken = 0
    @AppStorage(HomeLayoutStore.storageKey) private var homeLayoutRaw = ""
    @State private var showLedger = false
    @State private var showLearnHub = false
    @State private var showCardShop = false
    @State private var showFreeze = false
    @State private var showDonate = false
    @State private var showStreakMenu = false
    @State private var showStreakIntro = false
    @State private var showCustomize = false
    @State private var showCredit = false
    @State private var showPreBooking = false
    @State private var showSavings = false
    @State private var showSavingsIntro = false
    @State private var showZeitvertrag = false
    @State private var showLifeGarden = false
    @State private var showSalaryAdvance = false
    @State private var showLuckWheel = false
    @State private var showWeeklyReview = false
    @State private var appeared = false
    @State private var streakHoldExpand = false
    @State private var streakCelebrate = false
    @State private var lastSeenStreak = 0
    @State private var toast = ""
    @State private var toastVisible = false

    private var homeWidgets: [HomeWidgetKind] {
        _ = homeLayoutRaw
        return HomeLayoutStore.enabledOrdered
    }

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
        PaymentService.shared.dailyLimitToday(in: modelContext)
    }

    private var dailyRemaining: Int {
        PaymentService.shared.dailyRemaining(in: modelContext)
    }

    private var streakEnabled: Bool {
        PaymentService.shared.settings(in: modelContext).streakEnabled
    }

    private var streakCount: Int {
        settingsRows.first?.streakCount ?? PaymentService.shared.settings(in: modelContext).streakCount
    }

    private var openMustDoCount: Int {
        QuestPaymentGate.pendingMustDo(in: modelContext).count
    }

    private var openRequiredCount: Int {
        QuestPaymentGate.pendingRequired(in: modelContext).count
    }

    private var openQuestTotal: Int {
        let s = QuestPaymentGate.openQuestSummary(in: modelContext)
        return s.total
    }

    private var plantThirsty: Bool {
        LifeGardenService.featuredPlant(in: modelContext)?.needsWater == true
    }

    private var openDebt: (principal: Int, repay: Int, due: Date)? {
        CreditService.openDebt(in: modelContext)
    }

    private var redeemablePrebook: PreBooking? {
        ((try? modelContext.fetch(FetchDescriptor<PreBooking>())) ?? [])
            .first(where: { $0.status == .redeemable })
    }

    private var hasActiveSession: Bool {
        ActiveSessionStore.shared.session?.isActive == true
    }

    private var creditDueToday: Bool {
        guard let debt = openDebt else { return false }
        return Calendar.current.isDateInToday(debt.due) || debt.due < Date()
    }

    private var bannerPriority: HomeBannerPriority {
        HomeBannerPriority.resolve(
            hasSession: hasActiveSession,
            creditDueToday: creditDueToday,
            hasPrebook: redeemablePrebook != nil,
            hasCreditOpen: openDebt != nil
        )
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 18) {
                header

                // Urgent only when the matching optional widget is hidden.
                priorityAlertIfNeeded

                ForEach(homeWidgets) { kind in
                    widgetBlock(kind)
                        .opacity(appeared ? 1 : 0)
                        .offset(y: appeared ? 0 : 8)
                }
            }
            .id(homeRefreshToken)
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
        .onAppear(perform: onAppearHome)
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
        .fullScreenCover(isPresented: $showStreakMenu) {
            StreakDetailSheet()
        }
        .fullScreenCover(isPresented: $showStreakIntro) {
            StreakZeroIntroSheet()
        }
        .sheet(isPresented: $showCustomize) {
            HomeCustomizeSheet()
                .presentationDetents([.large])
        }
        .sheet(isPresented: $showCredit) {
            CreditView()
                .presentationDetents([.large])
        }
        .sheet(isPresented: $showPreBooking) {
            PreBookingHubView()
                .presentationDetents([.large])
        }
        .sheet(isPresented: $showSavingsIntro) {
            SavingsIntroView {
                _ = PaymentService.shared.openSavingsAccount(in: modelContext)
                showSavingsIntro = false
                showSavings = true
                flash("Sparkonto eröffnet", success: true)
            } onCancel: {
                showSavingsIntro = false
            }
            .presentationDetents([.medium])
        }
        .sheet(isPresented: $showSavings) {
            SavingsAccountView()
                .presentationDetents([.large])
        }
        .sheet(isPresented: $showZeitvertrag) {
            ZeitvertragHubView()
                .presentationDetents([.large])
        }
        .sheet(isPresented: $showLifeGarden) {
            LifeGardenHubView()
                .presentationDetents([.large])
        }
        .sheet(isPresented: $showSalaryAdvance) {
            SalaryAdvanceSheet()
                .presentationDetents([.large])
        }
        .sheet(isPresented: $showLuckWheel) {
            LuckWheelView()
                .presentationDetents([.large])
        }
        .sheet(isPresented: $showWeeklyReview) {
            WeeklyGeschafftSheet()
                .presentationDetents([.medium, .large])
        }
        .onChange(of: paymentRouter.wantsFreezeSheet) { _, wants in
            if wants { presentFreezeIfRequested() }
        }
        .onChange(of: paymentRouter.wantsCreditSheet) { _, wants in
            if wants { presentCreditIfRequested() }
        }
        .onChange(of: paymentRouter.wantsZeitvertragSheet) { _, wants in
            if wants { presentZeitvertragIfRequested() }
        }
        .onChange(of: paymentRouter.wantsLifeGardenSheet) { _, wants in
            if wants { presentLifeGardenIfRequested() }
        }
        .onReceive(NotificationCenter.default.publisher(for: .timepayPresentCredit)) { _ in
            showCredit = true
        }
        .onReceive(NotificationCenter.default.publisher(for: .timepayPresentAccountFreeze)) { _ in
            presentFreezeIfRequested()
        }
        .onReceive(NotificationCenter.default.publisher(for: .timepayPresentZeitvertrag)) { _ in
            showZeitvertrag = true
        }
        .onReceive(NotificationCenter.default.publisher(for: .timepayPresentLifeGarden)) { _ in
            showLifeGarden = true
        }
        .onReceive(NotificationCenter.default.publisher(for: .timepayStreakCredited)) { _ in
            homeRefreshToken += 1
            celebrateStreak()
        }
    }

    // MARK: - Header

    private var header: some View {
        HStack(spacing: 8) {
            HStack(spacing: 8) {
                Text("TIMEPAY")
                    .font(.system(size: 28, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                if streakEnabled {
                    streakFlame
                }
            }
            Spacer(minLength: 4)
            headerIconButton("slider.horizontal.3", label: "Home anpassen") {
                showCustomize = true
            }
            headerIconButton("heart.fill", label: "Spenden") {
                showDonate = true
            }
            headerIconButton("questionmark", label: "TIMEPAY kennenlernen") {
                showLearnHub = true
            }
        }
    }

    private var todayStrip: some View {
        HStack(spacing: 8) {
            todayPill("\(dailyRemaining)", "Limit") {
                PaymentHaptics.light()
                flash("Heute noch \(dailyRemaining) Min vom Limit", success: true)
            }
            todayPill("\(balance)", "Konto") {
                showLedger = true
            }
            todayPill(openRequiredCount > 0 ? "\(openRequiredCount)" : "✓", openRequiredCount > 0 ? "Quests" : "Quests") {
                PaymentRouter.shared.requestQuestsTab()
            }
            todayPill(plantThirsty ? "!" : "OK", "Garten") {
                showLifeGarden = true
            }
        }
    }

    private func todayPill(_ value: String, _ label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 2) {
                Text(value)
                    .font(.system(size: 14, weight: .bold, design: .rounded).monospacedDigit())
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                Text(label)
                    .font(.system(size: 10, weight: .semibold, design: .rounded))
                    .foregroundStyle(TimepayTheme.textSecondary)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 10)
            .background(
                Capsule()
                    .fill(TimepayTheme.accentCyan.opacity(0.16))
                    .overlay(Capsule().strokeBorder(TimepayTheme.accentCyan.opacity(0.4), lineWidth: 1))
            )
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
    }

    private var stickyTopThree: some View {
        HStack(spacing: 8) {
            stickyTile("building.columns.fill", "Sparen") { openSavings() }
            stickyTile("banknote", "Kredit") { showCredit = true }
            stickyTile("leaf.fill", "Garten") { showLifeGarden = true }
        }
    }

    private func stickyTile(_ icon: String, _ title: String, action: @escaping () -> Void) -> some View {
        Button {
            PaymentHaptics.light()
            action()
        } label: {
            HStack(spacing: 6) {
                Image(systemName: icon)
                    .font(.system(size: 13, weight: .semibold))
                Text(title)
                    .font(.system(size: 13, weight: .bold, design: .rounded))
            }
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 12)
            .background(
                Capsule()
                    .fill(Color.white.opacity(0.08))
                    .overlay(Capsule().strokeBorder(TimepayTheme.accentCyan.opacity(0.35), lineWidth: 1))
            )
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
    }

    private var questOpenChip: some View {
        Button {
            PaymentHaptics.warning()
            PaymentRouter.shared.requestQuestsTab()
        } label: {
            HStack(spacing: 8) {
                Image(systemName: openMustDoCount > 0 ? "exclamationmark.lock.fill" : "checklist")
                    .font(.system(size: 13, weight: .bold))
                Text(questChipTitle)
                    .font(.system(size: 13, weight: .bold, design: .rounded))
                Spacer(minLength: 4)
                Text("Zu Quests")
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                    .opacity(0.85)
                Image(systemName: "chevron.right")
                    .font(.system(size: 11, weight: .bold))
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(
                LinearGradient(
                    colors: openMustDoCount > 0
                        ? [Color.orange.opacity(0.85), Color.red.opacity(0.65)]
                        : [TimepayTheme.accentCyan.opacity(0.75), TimepayTheme.accentBlue.opacity(0.65)],
                    startPoint: .leading,
                    endPoint: .trailing
                ),
                in: Capsule()
            )
            .overlay(Capsule().strokeBorder(Color.white.opacity(0.25), lineWidth: 1))
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .contentShape(Capsule())
        .accessibilityLabel("Offene Quests")
        .accessibilityHint("Öffnet den Quests-Tab")
    }

    private var questChipTitle: String {
        if openMustDoCount > 0 {
            return openMustDoCount == 1 ? "1× Unbedingt offen" : "\(openMustDoCount)× Unbedingt offen"
        }
        if openRequiredCount == 1 { return "1 Pflicht-Quest offen" }
        return "\(openRequiredCount) Pflicht-Quests offen"
    }

    @ViewBuilder
    private var priorityAlertIfNeeded: some View {
        // Sticky alert when the matching widget is hidden, so urgent info never disappears.
        switch bannerPriority {
        case .session:
            if !HomeLayoutStore.isEnabled(.session) {
                ActiveSessionBanner(onStornoFeedback: { text, ok in flash(text, success: ok) }, compact: true)
            }
        case .creditDue:
            if !HomeLayoutStore.isEnabled(.credit), let debt = openDebt {
                homeCardButton { showCredit = true } label: {
                    creditCard(debt, dueHighlight: true)
                }
            }
        case .prebook:
            if !HomeLayoutStore.isEnabled(.prebook), let booking = redeemablePrebook {
                homeCardButton { showPreBooking = true } label: {
                    prebookCard(booking)
                }
            }
        case .creditOpen:
            if !HomeLayoutStore.isEnabled(.credit), let debt = openDebt {
                homeCardButton { showCredit = true } label: {
                    creditCard(debt, dueHighlight: false)
                }
            }
        case .none:
            EmptyView()
        }
    }

    // MARK: - Widgets

    @ViewBuilder
    private func widgetBlock(_ kind: HomeWidgetKind) -> some View {
        switch kind {
        case .card:
            VirtualTimeCard(
                balance: balance,
                cardNumber: cardNumber,
                skinId: PaymentService.shared.selectedCardId(in: modelContext),
                onTap: { showCardShop = true }
            )
        case .pay:
            VStack(alignment: .leading, spacing: 10) {
                Text("Bezahlen")
                    .font(.system(size: 13, weight: .semibold, design: .rounded))
                    .foregroundStyle(TimepayTheme.textSecondary)
                HStack(spacing: 10) {
                    payChip(1)
                    payChip(5)
                    payChip(10)
                }
            }
        case .ledger:
            ledgerPreview
        case .today:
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
                        .font(.system(size: 13, weight: .bold, design: .rounded))
                        .foregroundStyle(dailyRemaining == 0 ? TimepayTheme.danger : .white)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(
                            Capsule()
                                .fill((dailyRemaining == 0 ? TimepayTheme.danger : TimepayTheme.accentCyan).opacity(0.22))
                                .overlay(
                                    Capsule().strokeBorder(
                                        (dailyRemaining == 0 ? TimepayTheme.danger : TimepayTheme.accentCyan).opacity(0.5),
                                        lineWidth: 1
                                    )
                                )
                        )
                        .contentTransition(.numericText())
                }
            }
        case .weeklyReview:
            weeklyReviewCard
        case .session:
            ActiveSessionBanner(onStornoFeedback: { text, ok in flash(text, success: ok) })
                .animation(TimepayMotion.settle, value: ActiveSessionStore.shared.session?.endDate)
        case .credit:
            if let debt = openDebt {
                homeCardButton { showCredit = true } label: {
                    creditCard(debt, dueHighlight: creditDueToday)
                }
            } else {
                homeCardButton { showCredit = true } label: {
                    creditEmptyCard
                }
            }
        case .prebook:
            if let booking = redeemablePrebook {
                homeCardButton { showPreBooking = true } label: {
                    prebookCard(booking)
                }
            }
        case .freeze:
            toolRow(
                icon: "snowflake",
                title: "Konto einfrieren",
                subtitle: "Auszahlungen vorübergehend sperren",
                action: { showFreeze = true }
            )
        case .savings:
            toolRow(
                icon: "building.columns.fill",
                title: "Sparkonto",
                subtitle: savingsSubtitle,
                action: openSavings
            )
        case .donate:
            toolRow(
                icon: "heart.fill",
                title: "Spenden",
                subtitle: "Minuten bewusst abgeben",
                action: { showDonate = true }
            )
        case .zeitvertrag:
            homeCardButton { showZeitvertrag = true } label: {
                zeitvertragCard
            }
        case .lifeGarden:
            homeCardButton { showLifeGarden = true } label: {
                lifeGardenCard
            }
        case .tools:
            toolsGrid
        }
    }

    private var lifeGardenCard: some View {
        let plant = LifeGardenService.featuredPlant(in: modelContext)
        return GlassCard(padding: 14, corner: 18) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Life Garden")
                        .font(.system(size: 13, weight: .bold, design: .rounded))
                        .foregroundStyle(TimepayTheme.accentCyan)
                    if let plant {
                        Text(plant.displayName)
                            .font(.system(size: 15, weight: .semibold, design: .rounded))
                            .foregroundStyle(.white)
                        Text(LifeGardenService.statusLine(for: plant))
                            .font(.system(size: 11, weight: .medium, design: .rounded))
                            .foregroundStyle(plant.needsWater ? Color.orange : TimepayTheme.textSecondary)
                        Text(plant.stage.title)
                            .font(.system(size: 11, weight: .bold, design: .rounded))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(
                                Capsule()
                                    .fill(TimepayTheme.accentCyan.opacity(0.22))
                                    .overlay(Capsule().strokeBorder(TimepayTheme.accentCyan.opacity(0.45), lineWidth: 1))
                            )
                    } else {
                        Text("Noch keine Pflanze")
                            .font(.system(size: 15, weight: .semibold, design: .rounded))
                            .foregroundStyle(.white)
                        Text("Samen kaufen & pflegen")
                            .font(.system(size: 11, weight: .medium, design: .rounded))
                            .foregroundStyle(TimepayTheme.textSecondary)
                    }
                }
                Spacer()
                Image(systemName: plant?.stageSymbol ?? "leaf.fill")
                    .font(.system(size: 22, weight: .semibold))
                    .foregroundStyle(Color.green)
            }
        }
    }

    private var weeklyReviewCard: some View {
        let stats = WeeklyReviewService.stats(in: modelContext)
        return homeCardButton { showWeeklyReview = true } label: {
            GlassCard(padding: 14, corner: 18) {
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Text("Geschafft · Diese Woche")
                            .font(.system(size: 13, weight: .bold, design: .rounded))
                            .foregroundStyle(TimepayTheme.accentCyan)
                        Spacer()
                        Text(stats.weekLabel)
                            .font(.system(size: 11, weight: .semibold, design: .rounded))
                            .foregroundStyle(TimepayTheme.textSecondary)
                        Image(systemName: "chevron.right")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(TimepayTheme.accentCyan.opacity(0.8))
                    }
                    Text(WeeklyReviewService.summaryLine(stats))
                        .font(.system(size: 15, weight: .semibold, design: .rounded))
                        .foregroundStyle(.white)
                    HStack(spacing: 8) {
                        weekStatPill("−\(stats.spentMinutes)", "Ausgaben")
                        weekStatPill("+\(stats.questMinutes)", "Quest")
                        weekStatPill("\(stats.streakDays)", "Streak")
                    }
                }
            }
        }
    }

    private func weekStatPill(_ value: String, _ label: String) -> some View {
        VStack(spacing: 2) {
            Text(value)
                .font(.system(size: 14, weight: .bold, design: .rounded).monospacedDigit())
                .foregroundStyle(.white)
            Text(label)
                .font(.system(size: 10, weight: .semibold, design: .rounded))
                .foregroundStyle(TimepayTheme.textSecondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
        .background(
            Capsule()
                .fill(TimepayTheme.accentCyan.opacity(0.18))
                .overlay(Capsule().strokeBorder(TimepayTheme.accentCyan.opacity(0.4), lineWidth: 1))
        )
    }

    private var creditEmptyCard: some View {
        GlassCard(padding: 14, corner: 18) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Kredit")
                        .font(.system(size: 13, weight: .bold, design: .rounded))
                        .foregroundStyle(TimepayTheme.accentCyan)
                    Text("Noch kein Kredit")
                        .font(.system(size: 15, weight: .semibold, design: .rounded))
                        .foregroundStyle(.white)
                    Text("Bonität prüfen & Minuten leihen")
                        .font(.system(size: 11, weight: .medium, design: .rounded))
                        .foregroundStyle(TimepayTheme.textSecondary)
                }
                Spacer()
                Image(systemName: "banknote")
                    .foregroundStyle(TimepayTheme.accentCyan)
            }
        }
    }

    /// Full-card hit target (empty glass / padding counts), same feel as Kontoauszug.
    private func homeCardButton<Label: View>(
        _ action: @escaping () -> Void,
        @ViewBuilder label: () -> Label
    ) -> some View {
        Button {
            PaymentHaptics.light()
            action()
        } label: {
            label()
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .contentShape(Rectangle())
    }

    private var zeitvertragCard: some View {
        let active = ZeitvertragService.activeContract(in: modelContext)
        let penalty = ZeitvertragService.openPenaltyContract(in: modelContext)
        let day = QuestDay.key(in: modelContext)
        return GlassCard(padding: 14, corner: 18) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Zeitvertrag")
                        .font(.system(size: 13, weight: .bold, design: .rounded))
                        .foregroundStyle(TimepayTheme.accentCyan)
                    if let active {
                        Text("Noch \(PaymentService.lockLabel(active.remainingSeconds))")
                            .font(.system(size: 15, weight: .semibold, design: .rounded))
                            .foregroundStyle(.white)
                            .monospacedDigit()
                        let met = ZeitvertragService.dailyDutiesMet(active, dayKey: day, in: modelContext)
                        Text(met ? "Heutige Pflichten ok" : "Pflichten heute noch offen")
                            .font(.system(size: 11, weight: .medium, design: .rounded))
                            .foregroundStyle(met ? TimepayTheme.success : Color.orange)
                    } else if let penalty, penalty.penaltyOwed > 0 {
                        Text("Strafe \(penalty.penaltyOwed) Min offen")
                            .font(.system(size: 15, weight: .semibold, design: .rounded))
                            .foregroundStyle(TimepayTheme.danger)
                        Text("Tippen zum Hub")
                            .font(.system(size: 11, weight: .medium, design: .rounded))
                            .foregroundStyle(TimepayTheme.textSecondary)
                    } else {
                        Text("Kein aktiver Vertrag")
                            .font(.system(size: 15, weight: .semibold, design: .rounded))
                            .foregroundStyle(.white)
                        Text("Selbstverpflichtung starten")
                            .font(.system(size: 11, weight: .medium, design: .rounded))
                            .foregroundStyle(TimepayTheme.textSecondary)
                    }
                }
                Spacer()
                Image(systemName: "doc.text.fill")
                    .foregroundStyle(TimepayTheme.accentCyan)
            }
        }
    }

    private var savingsSubtitle: String {
        let sav = PaymentService.shared.savingsBalance(in: modelContext)
        if PaymentService.shared.isSavingsOpen(in: modelContext) {
            return "\(sav) Min zurückgelegt"
        }
        return "Minuten zur Seite legen"
    }

    private var toolsGrid: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Zeit-Tools")
                .font(.system(size: 13, weight: .semibold, design: .rounded))
                .foregroundStyle(TimepayTheme.textSecondary)
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                toolTile("snowflake", "Einfrieren") { showFreeze = true }
                toolTile("calendar.badge.clock", "PRE-BOOK") { showPreBooking = true }
                toolTile("heart.fill", "Spenden") { showDonate = true }
                toolTile("bolt.fill", "Vorschuss") { showSalaryAdvance = true }
                toolTile("sparkles", "Glücksrad") { showLuckWheel = true }
                toolTile("doc.text.fill", "Vertrag") { showZeitvertrag = true }
                toolTile("list.bullet.rectangle", "Auszug") { showLedger = true }
            }
        }
    }

    private func toolTile(_ icon: String, _ title: String, action: @escaping () -> Void) -> some View {
        Button {
            PaymentHaptics.light()
            action()
        } label: {
            HStack(spacing: 8) {
                Image(systemName: icon)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(TimepayTheme.accentCyan)
                Text(title)
                    .font(.system(size: 13, weight: .semibold, design: .rounded))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            .modifier(LiquidGlassPanel(corner: 16, interactive: true))
        }
        .buttonStyle(GlassPrimaryButtonStyle())
        .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private func toolRow(icon: String, title: String, subtitle: String, action: @escaping () -> Void) -> some View {
        homeCardButton(action) {
            GlassCard(padding: 14, corner: 18) {
                HStack(spacing: 12) {
                    Image(systemName: icon)
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(TimepayTheme.accentCyan)
                        .frame(width: 28)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(title)
                            .font(.system(size: 15, weight: .bold, design: .rounded))
                            .foregroundStyle(.white)
                        Text(subtitle)
                            .font(.system(size: 12, weight: .medium, design: .rounded))
                            .foregroundStyle(TimepayTheme.textSecondary)
                    }
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.right")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(TimepayTheme.accentCyan.opacity(0.8))
                }
            }
        }
    }

    private func creditCard(_ debt: (principal: Int, repay: Int, due: Date), dueHighlight: Bool) -> some View {
        GlassCard(padding: 14, corner: 18) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text(dueHighlight ? "Kredit fällig" : "Offener Kredit")
                        .font(.system(size: 13, weight: .bold, design: .rounded))
                        .foregroundStyle(dueHighlight ? TimepayTheme.danger : Color.orange)
                    Text("Noch \(debt.repay) Min zurück")
                        .font(.system(size: 14, weight: .medium, design: .rounded))
                        .foregroundStyle(.white)
                    Text(dueHighlight ? "Heute / überfällig — tippen zum Tilgen" : "Tippen für Kredit")
                        .font(.system(size: 11, weight: .medium, design: .rounded))
                        .foregroundStyle(TimepayTheme.textSecondary)
                }
                Spacer()
                Image(systemName: "banknote")
                    .foregroundStyle(TimepayTheme.accentCyan)
            }
        }
    }

    private func prebookCard(_ booking: PreBooking) -> some View {
        GlassCard(padding: 14, corner: 18) {
            VStack(alignment: .leading, spacing: 8) {
                Text("PRE-BOOKING einlösbar")
                    .font(.system(size: 12, weight: .bold, design: .rounded))
                    .foregroundStyle(TimepayTheme.accentCyan)
                Text("\(booking.minutesBooked) Min · tippen zum Einlösen")
                    .font(.system(size: 15, weight: .semibold, design: .rounded))
                    .foregroundStyle(.white)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var recentTransactions: [LedgerTransaction] {
        _ = homeRefreshToken
        var descriptor = FetchDescriptor<LedgerTransaction>(
            sortBy: [SortDescriptor(\.createdAt, order: .reverse)]
        )
        descriptor.fetchLimit = 4
        return (try? modelContext.fetch(descriptor)) ?? []
    }

    private var ledgerPreview: some View {
        let txs = recentTransactions
        return homeCardButton { showLedger = true } label: {
            GlassCard {
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Text(txs.isEmpty ? "Kontoauszug" : "Zuletzt")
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
                    if txs.isEmpty {
                        Text("Noch keine Buchungen — tippen zum Öffnen")
                            .font(.system(size: 14, weight: .medium, design: .rounded))
                            .foregroundStyle(TimepayTheme.textSecondary)
                    } else {
                        ForEach(txs, id: \.id) { tx in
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
            }
        }
    }

    // MARK: - Helpers

    private func openSavings() {
        if PaymentService.shared.isSavingsOpen(in: modelContext) {
            showSavings = true
        } else {
            showSavingsIntro = true
        }
    }

    private func onAppearHome() {
        HomeSessionRefresh.lightHomeAppear(in: modelContext)
        presentFreezeIfRequested()
        presentCreditIfRequested()
        presentZeitvertragIfRequested()
        presentLifeGardenIfRequested()
        homeRefreshToken += 1
        let before = streakCount
        let settlement = StreakService.evaluateAndCreditIfNeeded(in: modelContext)
        let after = PaymentService.shared.settings(in: modelContext).streakCount
        lastSeenStreak = UserDefaults.standard.integer(forKey: "timepay.streak.seen")
        if settlement.awarded || (after > lastSeenStreak && after > 0) {
            UserDefaults.standard.set(after, forKey: "timepay.streak.seen")
            celebrateStreak()
        } else if after != before, after > 0, after > lastSeenStreak {
            UserDefaults.standard.set(after, forKey: "timepay.streak.seen")
            celebrateStreak()
        }
        appeared = true
    }

    private func presentFreezeIfRequested() {
        guard paymentRouter.wantsFreezeSheet else { return }
        paymentRouter.clearFreezeRequest()
        showFreeze = true
    }

    private func presentCreditIfRequested() {
        guard paymentRouter.wantsCreditSheet else { return }
        paymentRouter.clearCreditRequest()
        showCredit = true
    }

    private func presentZeitvertragIfRequested() {
        guard paymentRouter.wantsZeitvertragSheet else { return }
        paymentRouter.clearZeitvertragRequest()
        showZeitvertrag = true
    }

    private func presentLifeGardenIfRequested() {
        guard paymentRouter.wantsLifeGardenSheet else { return }
        paymentRouter.clearLifeGardenRequest()
        showLifeGarden = true
    }

    private var streakFlame: some View {
        ZStack {
            Image(systemName: "flame.fill")
                .font(.system(size: streakHoldExpand ? 36 : 30, weight: .bold))
                .foregroundStyle(
                    LinearGradient(
                        colors: streakCount > 0
                            ? [Color(red: 1, green: 0.45, blue: 0.1), Color.red]
                            : [Color.orange.opacity(0.85), Color.orange.opacity(0.55)],
                        startPoint: .bottom,
                        endPoint: .top
                    )
                )
                .scaleEffect(streakCelebrate ? 1.22 : 1)

            // Hide the clipped "0" badge — empty flame invites the intro sheet.
            if streakCount > 0 {
                Text("\(streakCount)")
                    .font(.system(size: streakHoldExpand ? 15 : 12, weight: .black, design: .rounded).monospacedDigit())
                    .foregroundStyle(.white)
                    .shadow(color: .black.opacity(0.9), radius: 0, x: 0, y: 1)
                    .shadow(color: .black.opacity(0.5), radius: 2, y: 1)
                    .padding(.horizontal, streakHoldExpand ? 7 : 5)
                    .padding(.vertical, streakHoldExpand ? 3 : 2)
                    .background(
                        Capsule()
                            .fill(Color.black.opacity(0.72))
                            .overlay(Capsule().strokeBorder(Color.white.opacity(0.4), lineWidth: 0.9))
                    )
                    .offset(y: streakHoldExpand ? 3 : 5)
                    .scaleEffect(streakHoldExpand ? 1.2 : 1.0)
                    .animation(TimepayMotion.snappy, value: streakHoldExpand)
                    .animation(TimepayMotion.snappy, value: streakCount)
            }
        }
        .frame(width: streakHoldExpand ? 48 : 40, height: streakHoldExpand ? 48 : 42)
        .contentShape(Rectangle())
        .clipped(antialiased: false)
        .onTapGesture {
            PaymentHaptics.light()
            if streakCount > 0 {
                showStreakMenu = true
            } else {
                showStreakIntro = true
            }
        }
        .onLongPressGesture(minimumDuration: 0.35, pressing: { pressing in
            withAnimation(TimepayMotion.press) { streakHoldExpand = pressing }
            if pressing { PaymentHaptics.holdStart() }
        }, perform: {
            withAnimation(TimepayMotion.settle) { streakHoldExpand = false }
        })
        .accessibilityLabel(streakCount > 0 ? "Streak \(streakCount) Tage" : "Streak starten")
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
            .contentShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
            .modifier(LiquidGlassPanel(corner: 22, interactive: true))
        }
        .buttonStyle(GlassPrimaryButtonStyle())
        .contentShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
    }

    private func celebrateStreak() {
        guard !reduceMotion else { return }
        // Don't stack streak toast on top of other toasts.
        guard !toastVisible else { return }
        PaymentHaptics.successCascade()
        withAnimation(TimepayMotion.bloom) { streakCelebrate = true }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.6) {
            withAnimation { streakCelebrate = false }
        }
    }

    private func flash(_ text: String, success: Bool) {
        // Single toast lane — no stacked sheets; haptic once here.
        toast = text
        withAnimation(TimepayMotion.snappy) { toastVisible = true }
        if success { PaymentHaptics.soft() } else { PaymentHaptics.warning() }
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.2) {
            withAnimation { toastVisible = false }
        }
    }
}

// MARK: - Streak zero intro (full-height, swipe down to dismiss)

private struct StreakZeroIntroSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var flameOn = false

    var body: some View {
        ZStack {
            LiquidGlassBackground()
            VStack(spacing: 22) {
                Spacer(minLength: 12)
                ZStack {
                    Circle()
                        .fill(
                            RadialGradient(
                                colors: [Color.orange.opacity(0.35), Color.clear],
                                center: .center,
                                startRadius: 10,
                                endRadius: 120
                            )
                        )
                        .frame(width: 220, height: 220)
                    Image(systemName: "flame.fill")
                        .font(.system(size: 92, weight: .bold))
                        .foregroundStyle(
                            LinearGradient(
                                colors: [Color(red: 1, green: 0.55, blue: 0.15), Color.red],
                                startPoint: .bottom,
                                endPoint: .top
                            )
                        )
                        .symbolEffect(.pulse, options: .repeating.speed(0.35), isActive: !reduceMotion && flameOn)
                        .scaleEffect(flameOn ? 1 : 0.7)
                        .opacity(flameOn ? 1 : 0.4)
                }
                .frame(height: 200)

                Text("Streak starten")
                    .font(.system(size: 28, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                Text("Erledige jeden Tag alle Pflicht-Quests und bleib unter dem Tageslimit. Dann wächst die Flamme — und du holst dir den Streak-Bonus.")
                    .font(.system(size: 15, weight: .medium, design: .rounded))
                    .foregroundStyle(TimepayTheme.textSecondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 8)

                Text("Zum Schließen nach unten ziehen")
                    .font(.system(size: 13, weight: .semibold, design: .rounded))
                    .foregroundStyle(TimepayTheme.accentCyan)
                    .padding(.top, 4)

                Spacer()
                Button {
                    PaymentHaptics.soft()
                    dismiss()
                } label: {
                    Text("Verstanden")
                        .font(.system(size: 16, weight: .bold, design: .rounded))
                        .foregroundStyle(.black)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(TimepayTheme.accentCyan, in: Capsule())
                }
                .buttonStyle(GlassPrimaryButtonStyle())
                .padding(.horizontal, 8)
                .padding(.bottom, 12)
            }
            .padding(22)
        }
        .preferredColorScheme(.dark)
        .onAppear {
            withAnimation(TimepayMotion.bloom) { flameOn = true }
        }
    }
}

// MARK: - Streak detail

private struct StreakDetailSheet: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @State private var dragY: CGFloat = 0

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

    private var protectionTitle: String {
        switch StreakService.todayProtectionStatus(in: modelContext) {
        case .protectedAwarded: return "Ja — heute geschützt"
        case .dutiesIncomplete: return "Noch nicht — Pflichten offen"
        case .limitBroken: return "Nein — Tageslimit überschritten"
        case .readyNotYetPaid: return "Bereit — Bonus folgt"
        }
    }

    private var protectionDetail: String {
        switch StreakService.todayProtectionStatus(in: modelContext) {
        case .protectedAwarded:
            return "Alle Pflicht-Quests erledigt und Limit eingehalten. Streak-Bonus ist gutgeschrieben."
        case .dutiesIncomplete:
            return "Erledige zuerst alle Pflicht-Quests (und Unbedingt), damit der Tag zählt."
        case .limitBroken:
            return "Du hast mehr als dein Tageslimit ausgegeben — heute kein Streak-Schutz."
        case .readyNotYetPaid:
            return "Pflichten und Limit sind ok. Öffne die App erneut oder hak die letzte Quest ab."
        }
    }

    var body: some View {
        ZStack {
            LiquidGlassBackground()
            VStack(alignment: .leading, spacing: 18) {
                Capsule()
                    .fill(Color.white.opacity(0.28))
                    .frame(width: 40, height: 5)
                    .frame(maxWidth: .infinity)
                    .padding(.top, 8)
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
                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(.white.opacity(0.85))
                            .frame(width: 32, height: 32)
                            .background(.ultraThinMaterial, in: Circle())
                    }
                    .buttonStyle(.plain)
                }

                GlassCard(padding: 14, corner: 18) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Heute schon geschützt?")
                            .font(.system(size: 12, weight: .bold, design: .rounded))
                            .foregroundStyle(TimepayTheme.textSecondary)
                        Text(protectionTitle)
                            .font(.system(size: 17, weight: .bold, design: .rounded))
                            .foregroundStyle(.white)
                        Text(protectionDetail)
                            .font(.system(size: 13, weight: .medium, design: .rounded))
                            .foregroundStyle(TimepayTheme.textSecondary)
                    }
                }

                GlassCard(padding: 14, corner: 18) {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Diese Woche")
                            .font(.system(size: 12, weight: .bold, design: .rounded))
                            .foregroundStyle(TimepayTheme.textSecondary)
                        HStack(spacing: 6) {
                            ForEach(Array(StreakService.weekTimeline(in: modelContext).enumerated()), id: \.offset) { _, day in
                                VStack(spacing: 6) {
                                    Text(day.dayLabel)
                                        .font(.system(size: 11, weight: .bold, design: .rounded))
                                        .foregroundStyle(day.isToday ? Color.white : TimepayTheme.textSecondary)
                                    ZStack {
                                        Circle()
                                            .fill(day.success ? Color.orange : Color.white.opacity(0.12))
                                            .frame(width: 14, height: 14)
                                        if day.isToday {
                                            Circle().strokeBorder(TimepayTheme.accentCyan, lineWidth: 1.5)
                                                .frame(width: 18, height: 18)
                                        }
                                    }
                                    .frame(height: 18)
                                }
                                .frame(maxWidth: .infinity)
                            }
                        }
                    }
                }

                GlassCard(padding: 14, corner: 18) {
                    VStack(alignment: .leading, spacing: 10) {
                        statRow("Offene Pflicht-Quests", "\(openRequired)")
                        statRow("Unbedingt (Pay-Gate)", "\(openMustDo)")
                        statRow("Streak-Tage", "\(streak)")
                    }
                }

                Spacer(minLength: 8)
                Button("Schließen") { dismiss() }
                    .font(.system(size: 16, weight: .semibold, design: .rounded))
                    .foregroundStyle(TimepayTheme.accentCyan)
                    .frame(maxWidth: .infinity)
            }
            .padding(22)
            .offset(y: max(0, dragY))
        }
        .preferredColorScheme(.dark)
        .gesture(
            DragGesture()
                .onChanged { value in
                    if value.translation.height > 0 { dragY = value.translation.height }
                }
                .onEnded { value in
                    if value.translation.height > 120 {
                        dismiss()
                    } else {
                        withAnimation(.spring(response: 0.35, dampingFraction: 0.86)) { dragY = 0 }
                    }
                }
        )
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


// MARK: - Weekly "Geschafft"

private struct WeeklyGeschafftSheet: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    private var stats: WeeklyReviewStats {
        WeeklyReviewService.stats(in: modelContext)
    }

    var body: some View {
        ZStack {
            LiquidGlassBackground()
            VStack(alignment: .leading, spacing: 18) {
                Capsule()
                    .fill(Color.white.opacity(0.28))
                    .frame(width: 40, height: 5)
                    .frame(maxWidth: .infinity)
                    .padding(.top, 10)

                Text("Geschafft")
                    .font(.system(size: 28, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                Text(stats.weekLabel)
                    .font(.system(size: 13, weight: .semibold, design: .rounded))
                    .foregroundStyle(TimepayTheme.textSecondary)

                GlassCard(padding: 16, corner: 18) {
                    VStack(alignment: .leading, spacing: 12) {
                        Text(WeeklyReviewService.summaryLine(stats))
                            .font(.system(size: 17, weight: .semibold, design: .rounded))
                            .foregroundStyle(.white)
                        Text("Ein kurzer Blick auf die Woche — tippen und weiter.")
                            .font(.system(size: 13, weight: .medium, design: .rounded))
                            .foregroundStyle(TimepayTheme.textSecondary)
                    }
                }

                HStack(spacing: 10) {
                    weekPill("−\(stats.spentMinutes)", "Ausgaben")
                    weekPill("+\(stats.questMinutes)", "Quest")
                    weekPill("\(stats.streakDays)", "Streak")
                }

                Spacer(minLength: 8)
                Button("Weiter so") {
                    PaymentHaptics.success()
                    dismiss()
                }
                .font(.system(size: 16, weight: .bold, design: .rounded))
                .foregroundStyle(.black)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
                .background(TimepayTheme.accentCyan, in: Capsule())
                .buttonStyle(GlassPrimaryButtonStyle())
            }
            .padding(22)
        }
        .preferredColorScheme(.dark)
    }

    private func weekPill(_ value: String, _ label: String) -> some View {
        VStack(spacing: 4) {
            Text(value)
                .font(.system(size: 18, weight: .bold, design: .rounded).monospacedDigit())
                .foregroundStyle(.white)
            Text(label)
                .font(.system(size: 11, weight: .semibold, design: .rounded))
                .foregroundStyle(TimepayTheme.textSecondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .background(Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}