import SwiftUI
import SwiftData

struct RootView: View {
    @Environment(\.modelContext) private var modelContext
    @StateObject private var flow = PaymentFlowModel()
    @StateObject private var nfcScanner = CoreNFCPaymentScanner()
    @State private var tab: TimepayTab = .home

    var body: some View {
        ZStack(alignment: .bottom) {
            LiquidGlassBackground()

            Group {
                switch tab {
                case .home:
                    DashboardView()
                case .wallet:
                    WalletView()
                case .nfc:
                    NFCSetupView()
                case .activities:
                    ActivitiesView()
                case .more:
                    SettingsView()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .padding(.bottom, 78)

            LiquidGlassTabBar(selection: $tab)
        }
        .environmentObject(flow)
        .environmentObject(nfcScanner)
        .preferredColorScheme(.dark)
        .onAppear {
            PaymentService.shared.ensureSeedData(in: modelContext)
            PaymentRouter.shared.attach(flow: flow, context: modelContext)
            NFCBridge.shared.attach(flow: flow, context: modelContext)
        }
        .fullScreenCover(isPresented: $flow.isPresenting) {
            PaymentView(flow: flow) {
                flow.dismiss()
            }
        }
        .onOpenURL { url in
            handleURL(url)
        }
    }

    private func handleURL(_ url: URL) {
        guard url.scheme == "timepay" else { return }
        let components = URLComponents(url: url, resolvingAgainstBaseURL: false)
        let items = components?.queryItems ?? []
        let minutes = Int(items.first { $0.name == "minutes" }?.value ?? "")
            ?? PaymentService.shared.settings(in: modelContext).defaultPayMinutes
        let tag = items.first { $0.name == "tag" }?.value
        let requestId = items.first { $0.name == "request" }?.value ?? UUID().uuidString

        let host = url.host?.lowercased() ?? ""
        let path = url.path.lowercased()
        guard host == "pay" || path.contains("pay") || url.absoluteString.contains("pay") else { return }

        Task {
            let ok = await BiometricAuth.authorizePayment()
            guard ok else { return }
            let request = PaymentRequest(
                amountMinutes: minutes,
                tagId: tag,
                requestId: requestId,
                source: .urlScheme
            )
            PaymentRouter.shared.enqueue(request, openUnlockShortcut: true)
        }
    }
}
