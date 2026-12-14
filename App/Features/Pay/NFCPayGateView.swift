import SwiftUI
import SwiftData

/// Shown when „Zahlungen nur mit NFC“ is on — in-app Pay must scan before Volume/Face ID.
struct NFCPayGateView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var nfcScanner: CoreNFCPaymentScanner

    var minutes: Int
    var onScanned: (Int) -> Void

    @State private var status = "iPhone an den TIMEPAY-Tag halten"
    @State private var failed = false
    @State private var started = false

    var body: some View {
        NavigationStack {
            ZStack {
                LiquidGlassBackground()
                VStack(spacing: 22) {
                    MorphingSymbol(systemName: failed ? "xmark.circle.fill" : "wave.3.right.circle.fill", size: 56, tint: failed ? TimepayTheme.danger : TimepayTheme.accentCyan)
                    Text("NFC-Scan nötig")
                        .font(.system(size: 24, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                    Text(status)
                        .font(.system(size: 15, weight: .medium, design: .rounded))
                        .foregroundStyle(TimepayTheme.textSecondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 24)

                    Text("Danach: zweimal Lauter → Face ID · \(max(1, minutes)) Min")
                        .font(.system(size: 13, weight: .semibold, design: .rounded))
                        .foregroundStyle(TimepayTheme.accentCyan)

                    if !nfcScanner.readingAvailable {
                        Text("In-App-NFC ist hier nicht verfügbar. Nutze Kurzbefehl-Automation mit NFC-Tag — die startet dieselbe Zahlungsbestätigung.")
                            .font(.system(size: 13, weight: .medium, design: .rounded))
                            .foregroundStyle(TimepayTheme.textSecondary)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 20)
                    }

                    Spacer(minLength: 8)

                    Button {
                        startScan()
                    } label: {
                        Text(nfcScanner.isScanning ? "Scanne…" : "Erneut scannen")
                            .font(.system(size: 17, weight: .bold, design: .rounded))
                            .foregroundStyle(.black)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 15)
                            .background(TimepayTheme.accentCyan, in: Capsule())
                    }
                    .buttonStyle(GlassPrimaryButtonStyle())
                    .disabled(nfcScanner.isScanning)
                    .padding(.horizontal, 24)

                    Button("Abbrechen") {
                        nfcScanner.stop()
                        dismiss()
                    }
                    .font(.system(size: 15, weight: .semibold, design: .rounded))
                    .foregroundStyle(TimepayTheme.textSecondary)
                    .padding(.bottom, 28)
                }
                .padding(.top, 40)
            }
            .navigationBarTitleDisplayMode(.inline)
            .onAppear {
                guard !started else { return }
                started = true
                startScan()
            }
            .onDisappear {
                nfcScanner.stop()
            }
        }
        .preferredColorScheme(.dark)
    }

    private func startScan() {
        failed = false
        status = nfcScanner.readingAvailable
            ? "iPhone an den TIMEPAY-Tag halten"
            : "In-App-NFC nicht verfügbar — Kurzbefehl mit NFC nutzen"
        let bridge = GateNFCDelegate(minutes: max(1, minutes), modelContext: modelContext) { amount in
            PaymentHaptics.success()
            onScanned(amount)
            dismiss()
        } onFail: { message in
            failed = true
            status = message
            PaymentHaptics.error()
        }
        GateNFCDelegate.current = bridge
        nfcScanner.delegate = bridge
        nfcScanner.startScan(defaultAmountMinutes: max(1, minutes))
    }
}

/// Temporary delegate while the gate sheet is open (does not replace app-wide NFCBridge permanently).
@MainActor
private final class GateNFCDelegate: CoreNFCPaymentScannerDelegate {
    static var current: GateNFCDelegate?

    private let minutes: Int
    private let modelContext: ModelContext
    private let onSuccess: (Int) -> Void
    private let onFail: (String) -> Void

    init(minutes: Int, modelContext: ModelContext, onSuccess: @escaping (Int) -> Void, onFail: @escaping (String) -> Void) {
        self.minutes = minutes
        self.modelContext = modelContext
        self.onSuccess = onSuccess
        self.onFail = onFail
    }

    func nfcScannerDidRead(tagUid: String, amountHint: Int?) {
        let bindings = (try? modelContext.fetch(FetchDescriptor<NFCTagBinding>())) ?? []
        let binding = bindings.first { $0.tagUid.caseInsensitiveCompare(tagUid) == .orderedSame }
        let amount = amountHint ?? binding?.amountMinutes ?? minutes
        onSuccess(max(1, amount))
        Self.current = nil
    }

    func nfcScannerDidFail(message: String) {
        onFail(message)
    }

    func nfcScannerDidBecomeUnavailable(message: String) {
        onFail(message)
    }
}