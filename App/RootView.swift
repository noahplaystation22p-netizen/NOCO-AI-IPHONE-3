import SwiftUI
import SwiftData

struct RootView: View {
    @Environment(\.modelContext) private var modelContext
    @StateObject private var flow = PaymentFlowModel()
    @StateObject private var nfcScanner = CoreNFCPaymentScanner()

    var body: some View {
        Group {
            if #available(iOS 18.0, *) {
                modernTabs
            } else {
                legacyTabs
            }
        }
        .tint(TimepayTheme.accentBlue)
        .environmentObject(flow)
        .environmentObject(nfcScanner)
        .preferredColorScheme(.dark)
        .onAppear {
            PaymentService.shared.ensureSeedData(in: modelContext)
            PaymentRouter.shared.attach(flow: flow, context: modelContext)
            NFCBridge.shared.attach(flow: flow, context: modelContext)
        }
        .fullScreenCover(isPresented: $flow.isVolumeConfirmPresenting) {
            VolumeConfirmPayView(minutes: flow.volumeConfirmMinutes) {
                flow.dismissVolumeConfirm()
            }
        }
        .fullScreenCover(isPresented: $flow.isPresenting) {
            PaymentView(flow: flow) {
                flow.dismiss()
            }
        }
        .onOpenURL(perform: handleURL)
    }

    @available(iOS 18.0, *)
    private var modernTabs: some View {
        TabView {
            Tab("Home", systemImage: "house.fill") {
                TimepayScreen { DashboardView() }
            }
            Tab("Aufstocken", systemImage: "plus.circle.fill") {
                TimepayScreen { TopUpPayView() }
            }
            Tab("Konto", systemImage: "person.fill") {
                TimepayScreen { SettingsView() }
            }
            Tab("NFC", systemImage: "wave.3.right") {
                TimepayScreen { NFCSetupView() }
            }
        }
    }

    private var legacyTabs: some View {
        TabView {
            TimepayScreen { DashboardView() }
                .tabItem { Label("Home", systemImage: "house.fill") }
            TimepayScreen { TopUpPayView() }
                .tabItem { Label("Aufstocken", systemImage: "plus.circle.fill") }
            TimepayScreen { SettingsView() }
                .tabItem { Label("Konto", systemImage: "person.fill") }
            TimepayScreen { NFCSetupView() }
                .tabItem { Label("NFC", systemImage: "wave.3.right") }
        }
    }

    private func handleURL(_ url: URL) {
        guard url.scheme == "timepay" else { return }
        let host = url.host?.lowercased() ?? ""
        let path = url.path.lowercased()

        if host == "home" || host == "paid" || host == "stay" || path.contains("paid") || path.contains("home") {
            flow.dismissVolumeConfirm()
            flow.dismiss()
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

        PaymentRouter.shared.presentVolumeConfirm(minutes: minutes)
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

/// Only top-up — pay lives on Home (1 / 5 / 10).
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
                    .background(Color.white, in: Capsule())
            }
            .buttonStyle(GlassPrimaryButtonStyle())
            .padding(.horizontal, 22)
            .padding(.bottom, 8)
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
