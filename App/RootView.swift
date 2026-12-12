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
            let paid = SalaryService.applyIfNeeded(in: modelContext)
            if paid > 0 {
                withAnimation { salaryToast = "Gehalt +\(paid) Min" }
                DispatchQueue.main.asyncAfter(deadline: .now() + 2.2) {
                    withAnimation { salaryToast = nil }
                }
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

    private var locked: Bool {
        PaymentService.shared.isTopUpLocked(in: modelContext)
    }

    private var unlockHint: String {
        let s = PaymentService.shared.settings(in: modelContext)
        if let date = s.topUpUnlockDate, date > Date() {
            return "Wieder ab \(date.formatted(date: .abbreviated, time: .shortened))"
        }
        return "Unter Konto wieder aktivierbar, wenn die Frist vorbei ist."
    }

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

            if locked {
                Spacer()
                Image(systemName: "lock.fill")
                    .font(.system(size: 44, weight: .semibold))
                    .foregroundStyle(TimepayTheme.danger)
                    .symbolEffect(.pulse, isActive: true)
                Text("Aufstocken gesperrt")
                    .font(.system(size: 22, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                Text(unlockHint)
                    .font(.system(size: 14, weight: .medium, design: .rounded))
                    .foregroundStyle(TimepayTheme.textSecondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 28)
                Text("Nur Gehalt / vorhandenes Guthaben — ehrlich bleiben.")
                    .font(.system(size: 13, weight: .medium, design: .rounded))
                    .foregroundStyle(TimepayTheme.accentCyan)
                    .padding(.top, 8)
                Spacer()
            } else {
                Text("Minuten nur nach Bestätigung der Aktivität + Face ID.")
                    .font(.system(size: 13, weight: .medium, design: .rounded))
                    .foregroundStyle(TimepayTheme.textSecondary)
                    .padding(.horizontal, 22)

                Spacer(minLength: 8)

                Text("\(amount)")
                    .font(.system(size: 72, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                    .contentTransition(.numericText())
                    .scaleEffect(amount > 0 ? 1.02 : 1)
                    .animation(.spring(response: 0.35, dampingFraction: 0.8), value: amount)

                Text("Minuten")
                    .font(.system(size: 16, weight: .medium, design: .rounded))
                    .foregroundStyle(TimepayTheme.textSecondary)

                if flashOK {
                    Text("Gutgeschrieben")
                        .font(.system(size: 14, weight: .semibold, design: .rounded))
                        .foregroundStyle(TimepayTheme.success)
                        .transition(.scale.combined(with: .opacity))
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
        }
        .sheet(isPresented: $showConfirm) {
            TopUpConfirmSheet(amount: amount) { success in
                showConfirm = false
                if success {
                    digits = "0"
                    withAnimation { flashOK = true }
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.6) {
                        withAnimation { flashOK = false }
                    }
                }
            }
            .presentationDetents([.large])
        }
        .onAppear {
            _ = PaymentService.shared.enableTopUpIfAllowed(in: modelContext)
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
