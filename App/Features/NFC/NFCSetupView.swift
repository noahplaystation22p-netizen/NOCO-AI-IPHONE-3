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

    private var unlockSummary: String {
        let s = PaymentService.shared.settings(in: modelContext)
        let one = s.unlockShortcutName.isEmpty ? "—" : s.unlockShortcutName
        let five = s.unlockShortcut5Min.isEmpty ? "—" : s.unlockShortcut5Min
        let ten = s.unlockShortcut10Min.isEmpty ? "—" : s.unlockShortcut10Min
        return "1: \(one) · 5: \(five) · 10: \(ten)"
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Text("NFC")
                    .font(.system(size: 28, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)

                Text("Tag → TIMEPAY öffnet 1‑Minuten‑Zahlung → 2× Lauter → Face ID → dein Jomo-Kurzbefehl.")
                    .font(.system(size: 15, weight: .medium, design: .rounded))
                    .foregroundStyle(TimepayTheme.textSecondary)

                stepCard(
                    number: "1",
                    title: "NFC-Automation (nur TIMEPAY)",
                    body: "Kurzbefehle → Automation → NFC → Sofort ausführen.\nAktion: TIMEPAY „1 Minute bezahlen“.\nNicht den Jomo-Befehl in die Automation legen."
                )
                stepCard(
                    number: "2",
                    title: "Jomo in Konto verknüpfen",
                    body: "Unter Konto je einen Unlock-Kurzbefehl für 1 / 5 / 10 Minuten eintragen.\n\(unlockSummary)"
                )
                stepCard(
                    number: "3",
                    title: "Bezahlen",
                    body: "Zweimal Lauter = bezahlen.\nZweimal Leiser / X = abbrechen.\nNach Face ID: grüner Haken + Sound + Unlock."
                )

                Group {
                    Text("Status")
                        .font(.system(size: 13, weight: .semibold, design: .rounded))
                        .foregroundStyle(TimepayTheme.textSecondary)
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Unlock-Kurzbefehle")
                        Text(unlockSummary)
                            .foregroundStyle(TimepayTheme.accentBlueSoft)
                            .lineLimit(2)
                    }
                    .font(.system(size: 14, weight: .medium, design: .rounded))
                    .foregroundStyle(.white)

                    HStack {
                        Text("In-App NFC-Reader")
                        Spacer()
                        Text(nfcScanner.readingAvailable ? "Aktiv" : "Shortcuts-NFC")
                            .foregroundStyle(nfcScanner.readingAvailable ? TimepayTheme.success : TimepayTheme.accentBlueSoft)
                    }
                    .font(.system(size: 15, weight: .medium, design: .rounded))
                    .foregroundStyle(.white)
                }

                Button {
                    PaymentRouter.shared.presentVolumeConfirm(minutes: 1, origin: .inApp)
                } label: {
                    Text("Test: 1 Minute Flow")
                        .font(.system(size: 16, weight: .bold, design: .rounded))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .background(TimepayTheme.accentGradient, in: Capsule())
                        .foregroundStyle(.white)
                }
                .buttonStyle(GlassPrimaryButtonStyle())
                .disabled(flow.isVolumeConfirmPresenting)

                if nfcScanner.readingAvailable {
                    Button("Tag zuordnen") { startBindScan() }
                        .foregroundStyle(TimepayTheme.accentCyan)
                }

                if let pendingUid {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("UID \(pendingUid)").font(.caption.monospaced())
                        TextField("Label", text: $label)
                        TimeWheels.IntWheel(title: "Betrag", value: $amount, range: 1...60, unit: "Min")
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
