import SwiftUI
import SwiftData

private enum AppTab: Hashable {
    case home
    case topUp
    case pay
    case account
}

struct RootView: View {
    @Environment(\.modelContext) private var modelContext
    @StateObject private var flow = PaymentFlowModel()
    @StateObject private var nfcScanner = CoreNFCPaymentScanner()
    @State private var tab: AppTab = .home
    @State private var showHowOnLaunch = false
    @State private var shortcutErrorMessage: String?
    @State private var showShortcutError = false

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
        .onAppear {
            PaymentService.shared.ensureSeedData(in: modelContext)
            _ = PaymentService.shared.todaySpent(in: modelContext)
            PaymentService.shared.syncSharedBalance(in: modelContext)
            ActiveSessionStore.shared.reloadFromDefaults()
            PaymentRouter.shared.attach(flow: flow, context: modelContext)
            NFCBridge.shared.attach(flow: flow, context: modelContext)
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
        // Avoid stacking over an incoming pay deep link.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) {
            guard !flow.isVolumeConfirmPresenting, !flow.isPresenting else { return }
            showHowOnLaunch = true
        }
    }

    /// System `Tab` API — Liquid Glass when built with Xcode 26+ SDK and run on iOS 26.
    @available(iOS 18.0, *)
    private var modernTabs: some View {
        TabView(selection: $tab) {
            Tab("Home", systemImage: "house.fill", value: .home) {
                TimepayScreen { DashboardView() }
            }
            Tab("Aufstocken", systemImage: "plus.circle.fill", value: .topUp) {
                TimepayScreen { TopUpPayView() }
            }
            Tab("Pay", systemImage: "wave.3.right", value: .pay) {
                TimepayScreen {
                    Color.clear
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
            Tab("Konto", systemImage: "person.fill", value: .account) {
                TimepayScreen { SettingsView() }
            }
        }
        .modifier(LiquidGlassTabChrome())
    }

    private var legacyTabs: some View {
        TabView(selection: $tab) {
            TimepayScreen { DashboardView() }
                .tabItem { Label("Home", systemImage: "house.fill") }
                .tag(AppTab.home)
            TimepayScreen { TopUpPayView() }
                .tabItem { Label("Aufstocken", systemImage: "plus.circle.fill") }
                .tag(AppTab.topUp)
            TimepayScreen { Color.clear }
                .tabItem { Label("Pay", systemImage: "wave.3.right") }
                .tag(AppTab.pay)
            TimepayScreen { SettingsView() }
                .tabItem { Label("Konto", systemImage: "person.fill") }
                .tag(AppTab.account)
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

        let components = URLComponents(url: url, resolvingAgainstBaseURL: false)
        let items = components?.queryItems ?? []
        let minutes = Int(items.first { $0.name == "minutes" }?.value ?? "")
            ?? PaymentService.shared.settings(in: modelContext).defaultPayMinutes

        guard host == "pay" || path.contains("pay") || url.absoluteString.contains("pay") else { return }

        tab = .home
        PaymentRouter.shared.presentVolumeConfirm(minutes: minutes)
    }
}

/// iOS 26 Liquid Glass comes from the system TabView when built with the iOS 26 SDK.
/// Minimize-on-scroll is the main opt-in polish; do not paint custom tab-bar backgrounds.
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

/// Only top-up — pay lives on Home (1 / 5 / 10) + Pay tab.
struct TopUpPayView: View {
    @Environment(\.modelContext) private var modelContext
    @State private var digits = "0"
    @State private var showConfirm = false
    @State private var flashOK = false

    private var amount: Int { Int(digits) ?? 0 }

    var body: some View {
        VStack(spacing: 18) {
            HStack {
                Text("Aufstocken")
                    .font(.system(size: 28, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                Spacer()
            }
            .padding(.horizontal, 22)
            .padding(.top, 12)

            Text("Minuten nur nach Bestätigung der Aktivität + Face ID.")
                .font(.system(size: 13, weight: .medium, design: .rounded))
                .foregroundStyle(TimepayTheme.textSecondary)
                .padding(.horizontal, 22)

            Spacer(minLength: 8)

            Text("\(amount)")
                .font(.system(size: 72, weight: .bold, design: .rounded))
                .foregroundStyle(.white)
                .contentTransition(.numericText())

            Text("Minuten")
                .font(.system(size: 16, weight: .medium, design: .rounded))
                .foregroundStyle(TimepayTheme.textSecondary)

            if flashOK {
                Text("Gutgeschrieben")
                    .font(.system(size: 14, weight: .semibold, design: .rounded))
                    .foregroundStyle(TimepayTheme.success)
            }

            Spacer(minLength: 8)

            keypad

            Button {
                guard amount > 0 else { return }
                PaymentHaptics.light()
                showConfirm = true
            } label: {
                Text("Weiter zur Bestätigung")
                    .font(.system(size: 17, weight: .bold, design: .rounded))
                    .foregroundStyle(.black)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 16)
                    .background {
                        Capsule()
                            .fill(.ultraThinMaterial)
                            .overlay(Capsule().fill(Color.white.opacity(0.92)))
                    }
            }
            .buttonStyle(GlassPrimaryButtonStyle())
            .padding(.horizontal, 22)
            .padding(.bottom, 88)
            .disabled(amount == 0)
            .opacity(amount == 0 ? 0.45 : 1)
        }
        .sheet(isPresented: $showConfirm) {
            TopUpConfirmSheet(amount: amount) { success in
                showConfirm = false
                if success {
                    digits = "0"
                    flashOK = true
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.6) { flashOK = false }
                }
            }
            .presentationDetents([.large])
        }
    }

    private var keypad: some View {
        let keys: [[String]] = [
            ["1", "2", "3"],
            ["4", "5", "6"],
            ["7", "8", "9"],
            [",", "0", "⌫"]
        ]
        return VStack(spacing: 10) {
            ForEach(keys, id: \.self) { row in
                HStack(spacing: 10) {
                    ForEach(row, id: \.self) { key in
                        Button {
                            tap(key)
                        } label: {
                            Text(key)
                                .font(.system(size: 26, weight: .medium, design: .rounded))
                                .foregroundStyle(.white)
                                .frame(maxWidth: .infinity)
                                .frame(height: 58)
                                .background {
                                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                                        .fill(.ultraThinMaterial)
                                        .overlay {
                                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                                .fill(Color.white.opacity(0.06))
                                        }
                                        .overlay {
                                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                                .strokeBorder(Color.white.opacity(0.14), lineWidth: 1)
                                        }
                                }
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
        .padding(.horizontal, 22)
    }

    private func tap(_ key: String) {
        PaymentHaptics.soft()
        if key == "⌫" {
            if digits.count <= 1 { digits = "0" }
            else { digits.removeLast() }
            return
        }
        if key == "," { return }
        if digits == "0" { digits = key }
        else if digits.count < 3 { digits += key }
    }
}
