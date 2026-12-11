import SwiftUI
import SwiftData

struct NFCSetupView: View {
    @Environment(\.modelContext) private var modelContext
    @EnvironmentObject private var flow: PaymentFlowModel
    @EnvironmentObject private var nfcScanner: CoreNFCPaymentScanner
    @Query(sort: \NFCTagBinding.createdAt) private var bindings: [NFCTagBinding]

    @State private var label = "Tag 1 Min"
    @State private var amount = 1
    @State private var pendingUid: String?
    @State private var statusMessage = ""

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    Text("NFC-Zahlung")
                        .font(.system(size: 28, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)

                    Text("Du meinst NFC (Near Field Communication) — den physischen Tag im Zimmer. So nutzt du ihn mit TIMEPAY:")
                        .font(.system(size: 15, weight: .medium, design: .rounded))
                        .foregroundStyle(TimepayTheme.textSecondary)

                    stepCard(
                        number: "1",
                        title: "Leeren NFC-Tag bereitlegen",
                        body: "NTAG215 am besten leer lassen. Shortcuts erkennt die Tag-UID — kein Link auf den Tag schreiben."
                    )
                    stepCard(
                        number: "2",
                        title: "Kurzbefehl-Automation anlegen",
                        body: "Kurzbefehle → Automation → NFC → Tag scannen → „Sofort ausführen“.\nAktion: TIMEPAY „Bezahlen und entsperren“ → Minuten = 1 (oder 2/3/5).\nOptional: vorher „Genug Guthaben?“."
                    )
                    stepCard(
                        number: "3",
                        title: "iPhone an Tag halten",
                        body: "Display an, entsperrt. TIMEPAY bucht die Minuten und startet deinen Unlock-Kurzbefehl (Jomo). Face ID kommt, wenn die App die Zahlung zeigt."
                    )

                    Group {
                        Text("Status")
                            .font(.system(size: 13, weight: .semibold, design: .rounded))
                            .foregroundStyle(TimepayTheme.textSecondary)
                        HStack {
                            Text("In-App NFC-Reader")
                            Spacer()
                            Text(nfcScanner.readingAvailable ? "Aktiv" : "Aus (Shortcuts-NFC nutzen)")
                                .foregroundStyle(nfcScanner.readingAvailable ? TimepayTheme.success : TimepayTheme.accentBlueSoft)
                        }
                        .font(.system(size: 15, weight: .medium, design: .rounded))
                        .foregroundStyle(.white)

                        Text(nfcScanner.readingAvailable
                             ? "Dieser Build kann Tags auch in der App lesen."
                             : "Diese IPA hat kein NFC-Entitlement. Physisches Zahlen läuft über die Shortcuts-NFC-Automation oben — das ist der vorgesehene Weg.")
                            .font(.caption)
                            .foregroundStyle(TimepayTheme.textSecondary)
                    }

                    Button {
                        Task { await startPayScan() }
                    } label: {
                        Text(nfcScanner.readingAvailable ? "In-App scannen & zahlen" : "Testzahlung ohne Tag (\(amount) Min)")
                            .font(.system(size: 16, weight: .bold, design: .rounded))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 16)
                            .background(TimepayTheme.accentGradient, in: Capsule())
                            .foregroundStyle(.white)
                    }
                    .buttonStyle(GlassPrimaryButtonStyle())
                    .disabled(flow.isPresenting)

                    if nfcScanner.readingAvailable {
                        Button("Tag zuordnen") { startBindScan() }
                            .foregroundStyle(TimepayTheme.accentCyan)
                    }

                    if let pendingUid {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("UID \(pendingUid)").font(.caption.monospaced())
                            TextField("Label", text: $label)
                            Stepper("\(amount) Min", value: $amount, in: 1...60, step: 1)
                            Button("Speichern") {
                                modelContext.insert(NFCTagBinding(tagUid: pendingUid, amountMinutes: amount, label: label))
                                try? modelContext.save()
                                self.pendingUid = nil
                                statusMessage = "Tag gespeichert"
                            }
                        }
                    }

                    if !bindings.isEmpty {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Registrierte Tags").font(.headline).foregroundStyle(.white)
                            ForEach(bindings, id: \.tagUid) { b in
                                Text("\(b.label) · \(b.amountMinutes) Min")
                                    .foregroundStyle(TimepayTheme.textSecondary)
                            }
                        }
                    }

                    if !statusMessage.isEmpty {
                        Text(statusMessage)
                            .font(.caption)
                            .foregroundStyle(TimepayTheme.accentBlueSoft)
                    }
                }
                .padding(22)
                .padding(.bottom, 24)
            }
            .toolbar(.hidden, for: .navigationBar)
        }
    }

    private func stepCard(number: String, title: String, body: String) -> some View {
        HStack(alignment: .top, spacing: 14) {
            Text(number)
                .font(.system(size: 16, weight: .bold, design: .rounded))
                .foregroundStyle(.white)
                .frame(width: 32, height: 32)
                .background(TimepayTheme.accentGradient, in: Circle())
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.system(size: 16, weight: .semibold, design: .rounded))
                    .foregroundStyle(.white)
                Text(body)
                    .font(.system(size: 13, weight: .regular, design: .rounded))
                    .foregroundStyle(TimepayTheme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    @MainActor
    private func startPayScan() async {
        let authorized = await BiometricAuth.authorizePayment()
        guard authorized else {
            statusMessage = "\(BiometricAuth.biometryLabel) abgebrochen"
            return
        }
        let mins = PaymentService.shared.settings(in: modelContext).defaultPayMinutes
        amount = mins
        if nfcScanner.readingAvailable {
            nfcScanner.delegate = NFCBridge.shared
            NFCBridge.shared.attach(flow: flow, context: modelContext)
            nfcScanner.startScan(defaultAmountMinutes: mins)
        } else {
            let request = PaymentRequest(amountMinutes: mins, requestId: UUID().uuidString, source: .manual)
            flow.runPayment(request: request, context: modelContext, openUnlockShortcut: true)
            statusMessage = "Testzahlung — für echten Tag: Shortcuts-NFC-Automation"
        }
    }

    private func startBindScan() {
        let binder = TagBindDelegate { uid in
            pendingUid = uid
            statusMessage = "Tag gelesen"
        } onFail: { message in
            statusMessage = message
        }
        TagBindDelegate.current = binder
        nfcScanner.delegate = binder
        nfcScanner.startScan(defaultAmountMinutes: amount)
    }
}

@MainActor
private final class TagBindDelegate: CoreNFCPaymentScannerDelegate {
    static var current: TagBindDelegate?
    private let onRead: (String) -> Void
    private let onFail: (String) -> Void

    init(onRead: @escaping (String) -> Void, onFail: @escaping (String) -> Void) {
        self.onRead = onRead
        self.onFail = onFail
    }

    func nfcScannerDidRead(tagUid: String, amountHint: Int?) { onRead(tagUid) }
    func nfcScannerDidFail(message: String) { onFail(message) }
    func nfcScannerDidBecomeUnavailable(message: String) { onFail(message) }
}
