import SwiftUI
import SwiftData

struct RootView: View {
    @Environment(\.modelContext) private var modelContext
    @StateObject private var flow = PaymentFlowModel()
    @StateObject private var nfcScanner = CoreNFCPaymentScanner()
    @State private var tab: DockTab = .home
    @State private var showNFCSheet = false

    var body: some View {
        ZStack(alignment: .bottom) {
            LiquidGlassBackground()

            Group {
                switch tab {
                case .home:
                    DashboardView()
                case .pay:
                    TopUpPayView()
                case .account:
                    AccountHubView()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .safeAreaInset(edge: .bottom, spacing: 0) {
                Color.clear.frame(height: 88)
            }

            GlassDock(tab: $tab, onNFC: { showNFCSheet = true })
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
        .sheet(isPresented: $showNFCSheet) {
            NavigationStack {
                NFCSetupView()
                    .toolbar {
                        ToolbarItem(placement: .topBarTrailing) {
                            Button("Fertig") { showNFCSheet = false }
                        }
                    }
            }
            .environmentObject(flow)
            .environmentObject(nfcScanner)
            .preferredColorScheme(.dark)
            .presentationDetents([.large])
        }
        .onOpenURL(perform: handleURL)
    }

    private func handleURL(_ url: URL) {
        guard url.scheme == "timepay" else { return }
        let components = URLComponents(url: url, resolvingAgainstBaseURL: false)
        let items = components?.queryItems ?? []
        let minutes = Int(items.first { $0.name == "minutes" }?.value ?? "")
            ?? PaymentService.shared.settings(in: modelContext).defaultPayMinutes

        let host = url.host?.lowercased() ?? ""
        let path = url.path.lowercased()
        guard host == "pay" || path.contains("pay") || url.absoluteString.contains("pay") else { return }

        // NFC/Shortcuts URL → volume-confirm flow (not instant debit)
        PaymentRouter.shared.presentVolumeConfirm(minutes: minutes)
    }
}

/// Center dock tab: clean amount entry for topping up / manual pay start.
struct TopUpPayView: View {
    @Environment(\.modelContext) private var modelContext
    @EnvironmentObject private var flow: PaymentFlowModel
    @State private var digits = "0"
    @State private var mode: Mode = .pay

    enum Mode: String, CaseIterable {
        case pay = "Zahlen"
        case topUp = "Aufstocken"
    }

    private var amount: Int { Int(digits) ?? 0 }

    var body: some View {
        VStack(spacing: 18) {
            HStack {
                Text(mode == .pay ? "Zahlen" : "Aufstocken")
                    .font(.system(size: 28, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                Spacer()
            }
            .padding(.horizontal, 22)
            .padding(.top, 12)

            Picker("", selection: $mode) {
                ForEach(Mode.allCases, id: \.self) { Text($0.rawValue).tag($0) }
            }
            .pickerStyle(.segmented)
            .padding(.horizontal, 22)

            Spacer(minLength: 8)

            Text("\(amount)")
                .font(.system(size: 72, weight: .bold, design: .rounded))
                .foregroundStyle(.white)
                .contentTransition(.numericText())

            Text("Minuten")
                .font(.system(size: 16, weight: .medium, design: .rounded))
                .foregroundStyle(TimepayTheme.textSecondary)

            Spacer(minLength: 8)

            keypad

            Button {
                guard amount > 0 else { return }
                if mode == .pay {
                    PaymentRouter.shared.presentVolumeConfirm(minutes: amount)
                } else {
                    _ = PaymentService.shared.credit(
                        amountMinutes: amount,
                        note: "Aufstockung",
                        in: modelContext
                    )
                    digits = "0"
                }
            } label: {
                Text(mode == .pay ? "Weiter" : "Gutschreiben")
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
                                .background(Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
        .padding(.horizontal, 22)
    }

    private func tap(_ key: String) {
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

/// Konto hub: settings + light activity access, no cluttered wallet list.
struct AccountHubView: View {
    var body: some View {
        SettingsView()
    }
}
