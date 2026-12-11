import SwiftUI
import SwiftData

struct NFCSetupView: View {
    @Environment(\.modelContext) private var modelContext
    @EnvironmentObject private var flow: PaymentFlowModel
    @EnvironmentObject private var nfcScanner: CoreNFCPaymentScanner
    @Query(sort: \NFCTagBinding.createdAt) private var bindings: [NFCTagBinding]

    @State private var label = "Tag 15"
    @State private var amount = 15
    @State private var pendingUid: String?
    @State private var statusMessage: String = ""

    var body: some View {
        NavigationStack {
            ZStack {
                Color.clear
                List {
                    Section("Core NFC") {
                        HStack {
                            Text("Reader verfügbar")
                            Spacer()
                            Text(nfcScanner.readingAvailable ? "Ja" : "Nein")
                                .foregroundStyle(nfcScanner.readingAvailable ? TimepayTheme.success : TimepayTheme.danger)
                        }
                        Text(nfcScanner.readingAvailable
                             ? "with-nfc IPA oder Gerät unterstützt In-App-NFC."
                             : "Ohne NFC-Entitlement: Shortcuts-NFC nutzen (Docs/SHORTCUTS_JOMO.md).")
                            .font(.caption)
                            .foregroundStyle(.secondary)

                        Button("Scan & Pay · \(BiometricAuth.biometryLabel)") {
                            Task { await startPayScan() }
                        }
                        .disabled(flow.isPresenting)

                        Button("Tag für Zuordnung scannen") {
                            startBindScan()
                        }
                        .disabled(!nfcScanner.readingAvailable)
                    }

                    if let pendingUid {
                        Section("Neues Tag zuordnen") {
                            Text("UID: \(pendingUid)")
                                .font(.caption.monospaced())
                            TextField("Label", text: $label)
                            Stepper("Betrag: \(amount) Min", value: $amount, in: 5...120, step: 5)
                            Button("Speichern") {
                                modelContext.insert(NFCTagBinding(tagUid: pendingUid, amountMinutes: amount, label: label))
                                try? modelContext.save()
                                self.pendingUid = nil
                                statusMessage = "Tag gespeichert"
                            }
                        }
                    }

                    Section("Registrierte Tags") {
                        if bindings.isEmpty {
                            Text("Keine Tags")
                                .foregroundStyle(.secondary)
                        } else {
                            ForEach(bindings, id: \.tagUid) { binding in
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(binding.label)
                                    Text("\(binding.amountMinutes) Min · \(binding.tagUid)")
                                        .font(.caption.monospaced())
                                        .foregroundStyle(.secondary)
                                }
                            }
                            .onDelete { indexSet in
                                for i in indexSet { modelContext.delete(bindings[i]) }
                                try? modelContext.save()
                            }
                        }
                    }

                    if !statusMessage.isEmpty {
                        Section {
                            Text(statusMessage)
                                .foregroundStyle(TimepayTheme.textSecondary)
                        }
                    }
                }
                .scrollContentBackground(.hidden)
                .navigationTitle("NFC")
            }
        }
    }

    @MainActor
    private func startPayScan() async {
        let authorized = await BiometricAuth.authorizePayment()
        guard authorized else {
            statusMessage = "\(BiometricAuth.biometryLabel) abgebrochen – Zahlung nicht gestartet"
            return
        }

        let defaultAmount = PaymentService.shared.settings(in: modelContext).defaultPayMinutes
        if nfcScanner.readingAvailable {
            nfcScanner.delegate = NFCBridge.shared
            NFCBridge.shared.attach(flow: flow, context: modelContext)
            nfcScanner.startScan(defaultAmountMinutes: defaultAmount)
        } else {
            statusMessage = "NFC in der App nicht verfügbar – Shortcuts-NFC nutzen"
            let request = PaymentRequest(
                amountMinutes: defaultAmount,
                requestId: UUID().uuidString,
                source: .manual
            )
            flow.runPayment(request: request, context: modelContext, openUnlockShortcut: true)
        }
    }

    private func startBindScan() {
        let binder = TagBindDelegate { uid in
            pendingUid = uid
            statusMessage = "Tag gelesen – Betrag zuordnen"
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

    func nfcScannerDidRead(tagUid: String, amountHint: Int?) {
        onRead(tagUid)
    }

    func nfcScannerDidFail(message: String) {
        onFail(message)
    }

    func nfcScannerDidBecomeUnavailable(message: String) {
        onFail(message)
    }
}
