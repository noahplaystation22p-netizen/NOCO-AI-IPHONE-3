import SwiftUI
import SwiftData

private enum AppTab: Hashable {
    case home
    case quests
    case account
    case pay
}

struct RootView: View {
    @Environment(\.modelContext) private var modelContext
    @Query private var settingsRows: [AppSettings]
    @StateObject private var flow = PaymentFlowModel()
    @StateObject private var nfcScanner = CoreNFCPaymentScanner()
    @ObservedObject private var paymentRouter = PaymentRouter.shared
    @State private var tab: AppTab = .home
    @State private var showHowOnLaunch = false
    @State private var shortcutErrorMessage: String?
    @State private var showShortcutError = false
    @State private var salaryToast: String?
    @State private var freezeTick = Date()
    @State private var freezeBonusMinutes: Int?
    @State private var showFreezeBonus = false
    @State private var showNFCPayGate = false
    @State private var autoDonateMinutes: Int?
    @State private var showAutoDonateCelebration = false
    @Environment(\.scenePhase) private var scenePhase

    private var winterOn: Bool {
        let s = settingsRows.first
        return (s?.winterThemeOwned == true) && (s?.winterThemeEnabled == true)
    }

    private var freezeSettings: AppSettings {
        PaymentService.shared.settings(in: modelContext)
    }

    private var isFrozen: Bool {
        _ = freezeTick
        return PaymentService.shared.settings(in: modelContext).isAccountFrozen
    }

    var body: some View {
        rootWithCovers
    }

    private var rootTabs: some View {
        Group {
            if #available(iOS 18.0, *) {
                modernTabs
            } else {
                legacyTabs
            }
        }
        .tint(TimepayTheme.accentCyan)
        .environmentObject(flow)
        .environmentObject(nfcScanner)
        .environment(\.winterAtmosphere, winterOn)
        .preferredColorScheme(.dark)
    }

    private var rootWithOverlays: some View {
        rootTabs
        .overlay {
            // One global snow layer for the whole app — paused while card shop is open.
            if winterOn {
                WinterSnowOverlay(intensity: 12)
                    .ignoresSafeArea()
                    .allowsHitTesting(false)
                    .zIndex(40)
            }
        }
        .overlay(alignment: .top) {
            if let salaryToast {
                Text(salaryToast)
                    .font(.system(size: 13, weight: .semibold, design: .rounded))
                    .foregroundStyle(.black)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .background(TimepayTheme.success.opacity(0.95), in: Capsule())
                    .padding(.top, 56)
                    .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .overlay {
            if isFrozen, let end = freezeSettings.accountFreezeEndDate {
                AccountFreezeOverlay(
                    reason: freezeSettings.accountFreezeReason,
                    endDate: end,
                    bonusMinutes: FreezeBonus.minutes(
                        startedAtUnix: freezeSettings.accountFreezeStartedAt,
                        untilUnix: freezeSettings.accountFreezeUntil,
                        alreadyCreditedByDay: FreezeBonus.parseDayLedger(freezeSettings.freezeBonusDayLedgerCSV)
                    ).total
                )
                    .transition(.opacity)
                    .zIndex(50)
            }
        }
    }

    private var rootWithLifecycle: some View {
        rootWithOverlays
        .onAppear(perform: onAppearRoot)
        .onChange(of: paymentRouter.wantsFreezeSheet) { _, wants in
            if wants { tab = .home }
        }
        .onChange(of: paymentRouter.wantsCreditSheet) { _, wants in
            if wants { tab = .home }
        }
        .onChange(of: paymentRouter.wantsZeitvertragSheet) { _, wants in
            if wants { tab = .home }
        }
        .onChange(of: paymentRouter.wantsLifeGardenSheet) { _, wants in
            if wants { tab = .home }
        }
        .onReceive(NotificationCenter.default.publisher(for: .timepayPresentZeitvertrag)) { _ in
            tab = .home
        }
        .onReceive(NotificationCenter.default.publisher(for: .timepayPresentLifeGarden)) { _ in
            tab = .home
        }
        .onReceive(NotificationCenter.default.publisher(for: .timepayPresentHome)) { _ in
            tab = .home
        }
        .onChange(of: paymentRouter.wantsNFCPaySheet) { _, wants in
            if wants {
                tab = .home
                presentNFCPayGateIfRequested()
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .timepayPresentNFCPay)) { _ in
            tab = .home
            presentNFCPayGateIfRequested()
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                HomeSessionRefresh.runIfNeeded(in: modelContext)
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .timepayFeedbackToast)) { note in
            let text = (note.userInfo?["text"] as? String) ?? ""
            guard !text.isEmpty else { return }
            withAnimation { salaryToast = text }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.2) {
                withAnimation { salaryToast = nil }
            }
        }
        .onChange(of: paymentRouter.wantsQuestsTab) { _, wants in
            if wants {
                tab = .quests
                paymentRouter.clearQuestsTabRequest()
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .timepayPresentAccountFreeze)) { _ in
            tab = .home
        }
        .onReceive(NotificationCenter.default.publisher(for: .timepayPresentQuestsTab)) { _ in
            tab = .quests
            paymentRouter.clearQuestsTabRequest()
        }
        .onReceive(Timer.publish(every: 1, on: .main, in: .common).autoconnect()) { date in
            // Only tick while frozen — avoids rebuilding the whole tab tree every second.
            guard isFrozen else { return }
            freezeTick = date
            presentFreezeSettlementIfNeeded()
        }
        .onReceive(NotificationCenter.default.publisher(for: .timepayFreezeBonusCredited)) { note in
            let mins = (note.userInfo?["minutes"] as? Int) ?? 0
            guard mins > 0, !showFreezeBonus else { return }
            freezeBonusMinutes = mins
            showFreezeBonus = true
        }
        .onReceive(NotificationCenter.default.publisher(for: .timepayAutoDonateCompleted)) { note in
            let mins = (note.userInfo?["minutes"] as? Int) ?? 0
            guard mins > 0, !showAutoDonateCelebration else { return }
            autoDonateMinutes = mins
            showAutoDonateCelebration = true
        }
        .onReceive(NotificationCenter.default.publisher(for: .timepayStreakCredited)) { note in
            let mins = (note.userInfo?["minutes"] as? Int) ?? 0
            guard mins > 0 else { return }
            withAnimation { salaryToast = "Streak +\(mins) Min" }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.4) {
                withAnimation { salaryToast = nil }
            }
        }
    }

    private var rootWithCovers: some View {
        rootWithLifecycle
        .fullScreenCover(isPresented: $showFreezeBonus) {
            FreezeBonusCelebrationView(bonusMinutes: freezeBonusMinutes ?? 1) {
                showFreezeBonus = false
                freezeBonusMinutes = nil
            }
        }
        .fullScreenCover(isPresented: $showAutoDonateCelebration) {
            AutoDonateCelebrationView(minutes: autoDonateMinutes ?? 1) {
                showAutoDonateCelebration = false
                autoDonateMinutes = nil
            }
        }
        .sheet(isPresented: $showNFCPayGate, onDismiss: {
            paymentRouter.clearNFCPayRequest()
            nfcScanner.delegate = NFCBridge.shared
        }) {
            NFCPayGateView(minutes: paymentRouter.pendingNFCPayMinutes) { amount in
                paymentRouter.clearNFCPayRequest()
                PaymentRouter.shared.presentVolumeConfirm(minutes: amount, origin: .nfcScan)
            }
            .environmentObject(nfcScanner)
            .presentationDetents([.medium, .large])
        }
        .fullScreenCover(isPresented: $flow.isVolumeConfirmPresenting) {
            VolumeConfirmPayView(minutes: flow.volumeConfirmMinutes) {
                flow.dismissVolumeConfirm()
                tab = .home
            }
        }
        .fullScreenCover(isPresented: $flow.isPresenting) {
            PaymentView(flow: flow) {
                flow.dismiss()
                tab = .home
            }
        }
        .fullScreenCover(isPresented: $showHowOnLaunch) {
            OnboardingWhatIsView()
                .onDisappear { OnboardingProgress.whatDone = true }
        }
        .alert("Kurzbefehl-Fehler", isPresented: $showShortcutError) {
            Button("OK", role: .cancel) {}
            Button("Zu Konto") { tab = .account }
        } message: {
            Text(shortcutErrorMessage ?? "Kurzbefehl nicht gefunden. Name unter Konto prüfen.")
        }
        .onOpenURL(perform: handleURL)
        .onChange(of: tab) { old, new in
            guard new == .pay else { return }
            PaymentHaptics.medium()
            tab = old == .pay ? .home : old
            if PaymentService.shared.isAccountFrozen(in: modelContext) {
                PaymentHaptics.error()
                return
            }
            let gate = PaymentAuthorization.evaluatePayout(
                amountMinutes: PaymentService.shared.settings(in: modelContext).defaultPayMinutes,
                in: modelContext,
                ignoreCooling: true
            )
            if !gate.allowed, gate.block != nil {
                // Still open pay UI so the user sees the concrete block reason after volume/confirm.
            }
            let mins = PaymentService.shared.settings(in: modelContext).defaultPayMinutes
            PaymentRouter.shared.presentVolumeConfirm(minutes: max(1, mins))
        }
    }

    private func onAppearRoot() {
        HomeLayoutStore.migrateIfNeeded()
        PaymentService.shared.ensureSeedData(in: modelContext)
        let prefs = PaymentService.shared.settings(in: modelContext)
        PaymentSoundPlayer.syncFromSettings(prefs)
        PaymentHaptics.syncFromSettings(prefs)
        if let s = settingsRows.first {
            WinterThemeStore.syncOwnership(
                from: {
                    var d = FetchDescriptor<WalletState>()
                    d.fetchLimit = 1
                    return try? modelContext.fetch(d).first
                }(),
                settings: s
            )
        }
        PaymentRouter.shared.attach(flow: flow, context: modelContext)
        NFCBridge.shared.attach(flow: flow, context: modelContext)
        TimepayNotifier.requestPermissionIfNeeded()
        presentFreezeSettlementIfNeeded()
        let balanceBefore = PaymentService.shared.balance(in: modelContext)
        HomeSessionRefresh.runIfNeeded(in: modelContext)
        let balanceAfter = PaymentService.shared.balance(in: modelContext)
        if balanceAfter > balanceBefore {
            let delta = balanceAfter - balanceBefore
            withAnimation { salaryToast = "+\(delta) Min gutgeschrieben" }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.2) {
                withAnimation { salaryToast = nil }
            }
        } else {
            SalaryService.rescheduleReminder(in: modelContext)
        }
        maybePresentHowStory()
        if paymentRouter.wantsFreezeSheet { tab = .home }
        if paymentRouter.wantsCreditSheet { tab = .home }
        if paymentRouter.wantsZeitvertragSheet { tab = .home }
        if paymentRouter.wantsLifeGardenSheet { tab = .home }
    }

    private func maybePresentHowStory() {
        let settings = PaymentService.shared.settings(in: modelContext)
        // Toggle alone controls launch intro — ignore prior completion flags.
        guard settings.showHowStoryOnLaunch else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.55) {
            guard !flow.isVolumeConfirmPresenting, !flow.isPresenting else { return }
            showHowOnLaunch = true
        }
    }

    /// Settle expired freeze + Freeze Bonus; celebration comes via notification when credited.
    private func presentFreezeSettlementIfNeeded() {
        _ = PaymentService.shared.settleExpiredAccountFreeze(in: modelContext)
    }

    private func presentNFCPayGateIfRequested() {
        guard paymentRouter.wantsNFCPaySheet else { return }
        showNFCPayGate = true
    }

    @available(iOS 18.0, *)
    private var modernTabs: some View {
        TabView(selection: $tab) {
            Tab("Home", systemImage: "house.fill", value: .home) {
                TimepayScreen { DashboardView() }
            }
            Tab("Quests", systemImage: "checklist", value: .quests) {
                TimepayScreen { QuestsHomeView() }
            }
            Tab("Konto", systemImage: "person.fill", value: .account) {
                TimepayScreen { SettingsView() }
            }
            // Trailing, separated like PayPal — opens pay flow via onChange.
            Tab("Pay", systemImage: "wave.3.right", value: .pay, role: .search) {
                TimepayScreen {
                    Color.clear
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
        }
        .modifier(LiquidGlassTabChrome())
    }

    private var legacyTabs: some View {
        TabView(selection: $tab) {
            TimepayScreen { DashboardView() }
                .tabItem { Label("Home", systemImage: "house.fill") }
                .tag(AppTab.home)
            TimepayScreen { QuestsHomeView() }
                .tabItem { Label("Quests", systemImage: "checklist") }
                .tag(AppTab.quests)
            TimepayScreen { SettingsView() }
                .tabItem { Label("Konto", systemImage: "person.fill") }
                .tag(AppTab.account)
            TimepayScreen { Color.clear }
                .tabItem { Label("Pay", systemImage: "wave.3.right") }
                .tag(AppTab.pay)
        }
        .modifier(LiquidGlassTabChrome())
    }

    private func handleURL(_ url: URL) {
        guard url.scheme == "timepay" else { return }
        let host = url.host?.lowercased() ?? ""
        let path = url.path.lowercased()

        if host == "session" || host == "wallet" || host == "open" || host == "freeze" || host == "prebook"
            || path.contains("session") || path.contains("wallet") || path.contains("freeze") || path.contains("prebook") {
            flow.dismissVolumeConfirm()
            flow.dismiss()
            tab = host == "prebook" || path.contains("prebook") ? .account : .home
            ActiveSessionStore.shared.reloadFromDefaults()
            presentFreezeSettlementIfNeeded()
            PreBookingService.refreshStatuses(in: modelContext)
            PaymentHaptics.soft()
            return
        }

        if host == "storno" || path.contains("storno") {
            flow.dismissVolumeConfirm()
            flow.dismiss()
            tab = .home
            ActiveSessionStore.shared.reloadFromDefaults()
            PaymentHaptics.soft()
            // Stay in TIMEPAY after lock shortcut — do not suspend.
            return
        }

        if host == "postpay" || path.contains("postpay") {
            flow.dismissVolumeConfirm()
            flow.dismiss()
            tab = .home
            let dest = PaymentService.shared.settings(in: modelContext).postPayDestination
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                AppHomeExit.leaveAfterPay(destination: dest)
            }
            return
        }

        if host == "shortcut-error" || path.contains("shortcut-error") {
            flow.dismissVolumeConfirm()
            flow.dismiss()
            tab = .home
            shortcutErrorMessage =
                "Shortcuts konnte den Kurzbefehl nicht ausführen. Name unter Konto prüfen (Unlock / Sperren)."
            showShortcutError = true
            PaymentHaptics.error()
            return
        }

        if host == "home" || host == "paid" || host == "stay" || path.contains("paid") || path.contains("home") {
            flow.dismissVolumeConfirm()
            flow.dismiss()
            tab = .home
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) {
                AppHomeExit.leaveToHomeScreen()
            }
            return
        }

        if host == "session-end" || path.contains("session-end") {
            Task { await UnlockLiveActivityController.shared.endIfExpired(showFinished: true) }
            tab = .home
            return
        }

        let components = URLComponents(url: url, resolvingAgainstBaseURL: false)
        let items = components?.queryItems ?? []
        let minutes = Int(items.first { $0.name == "minutes" }?.value ?? "")
            ?? PaymentService.shared.settings(in: modelContext).defaultPayMinutes

        guard host == "pay" || path.contains("pay") || url.absoluteString.contains("pay") else { return }

        tab = .home
        PaymentRouter.shared.presentVolumeConfirm(minutes: minutes, origin: .shortcutOrURL)
    }
}

private struct LiquidGlassTabChrome: ViewModifier {
    func body(content: Content) -> some View {
        if #available(iOS 26.0, *) {
            content.tabBarMinimizeBehavior(.onScrollDown)
        } else {
            content
        }
    }
}

private struct TimepayScreen<Content: View>: View {
    @Environment(\.winterAtmosphere) private var winterOn
    @ViewBuilder var content: Content

    var body: some View {
        ZStack {
            LiquidGlassBackground(winterEnabled: winterOn)
            content
        }
    }
}

