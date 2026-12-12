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
    @StateObject private var flow = PaymentFlowModel()
    @StateObject private var nfcScanner = CoreNFCPaymentScanner()
    @State private var tab: AppTab = .home
    @State private var showHowOnLaunch = false
    @State private var shortcutErrorMessage: String?
    @State private var showShortcutError = false
    @State private var salaryToast: String?

    var body: some View {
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
        .preferredColorScheme(.dark)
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
        .onAppear {
            PaymentService.shared.ensureSeedData(in: modelContext)
            _ = PaymentService.shared.todaySpent(in: modelContext)
            PaymentService.shared.syncSharedBalance(in: modelContext)
            ActiveSessionStore.shared.reloadFromDefaults()
            PaymentRouter.shared.attach(flow: flow, context: modelContext)
            NFCBridge.shared.attach(flow: flow, context: modelContext)
            TimepayNotifier.requestPermissionIfNeeded()
            ActiveSessionStore.shared.cleanupExpiredSessions()
            let paid = SalaryService.applyIfNeeded(in: modelContext)
            if paid > 0 {
                withAnimation { salaryToast = "Gehalt +\(paid) Min" }
                DispatchQueue.main.asyncAfter(deadline: .now() + 2.2) {
                    withAnimation { salaryToast = nil }
                }
            } else {
                SalaryService.rescheduleReminder(in: modelContext)
            }
            maybePresentHowStory()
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
            HowTimepayWorksStoryView()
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
            let mins = PaymentService.shared.settings(in: modelContext).defaultPayMinutes
            tab = old == .pay ? .home : old
            PaymentRouter.shared.presentVolumeConfirm(minutes: max(1, mins))
        }
    }

    private func maybePresentHowStory() {
        let settings = PaymentService.shared.settings(in: modelContext)
        guard settings.showHowStoryOnLaunch else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) {
            guard !flow.isVolumeConfirmPresenting, !flow.isPresenting else { return }
            showHowOnLaunch = true
        }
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

        if host == "session" || host == "wallet" || host == "open"
            || path.contains("session") || path.contains("wallet") {
            flow.dismissVolumeConfirm()
            flow.dismiss()
            tab = .home
            ActiveSessionStore.shared.reloadFromDefaults()
            PaymentHaptics.soft()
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
        PaymentRouter.shared.presentVolumeConfirm(minutes: minutes)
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
    @ViewBuilder var content: Content

    var body: some View {
        ZStack {
            LiquidGlassBackground()
            content
        }
    }
}

