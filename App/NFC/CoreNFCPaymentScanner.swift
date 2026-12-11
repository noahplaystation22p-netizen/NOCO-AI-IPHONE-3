import Foundation
import CoreNFC

@MainActor
protocol CoreNFCPaymentScannerDelegate: AnyObject {
    func nfcScannerDidRead(tagUid: String, amountHint: Int?)
    func nfcScannerDidFail(message: String)
    func nfcScannerDidBecomeUnavailable(message: String)
}

/// In-app NFC reader. Requires the with-nfc IPA entitlement at install time.
/// Falls back gracefully when reading is unavailable (without-nfc build / free signing strip).
@MainActor
final class CoreNFCPaymentScanner: NSObject, ObservableObject {
    @Published private(set) var isScanning = false
    @Published private(set) var lastError: String?
    @Published private(set) var isReaderAvailable: Bool = false

    weak var delegate: CoreNFCPaymentScannerDelegate?

    private var tagSession: NFCTagReaderSession?
    private var ndefSession: NFCNDEFReaderSession?
    private var defaultAmount: Int = 15

    /// Hardware may support NFC even when this IPA lacks the reader entitlement (without-nfc build).
    var readingAvailable: Bool {
        #if NFC_ENTITLEMENT
        return NFCTagReaderSession.readingAvailable || NFCNDEFReaderSession.readingAvailable
        #else
        return false
        #endif
    }

    override init() {
        super.init()
        isReaderAvailable = readingAvailable
    }

    func startScan(defaultAmountMinutes: Int) {
        lastError = nil
        defaultAmount = defaultAmountMinutes
        isReaderAvailable = readingAvailable

        guard readingAvailable else {
            let message = "NFC in der App nicht verfügbar – Shortcuts-NFC nutzen"
            lastError = message
            delegate?.nfcScannerDidBecomeUnavailable(message: message)
            return
        }

        isScanning = true

        if NFCTagReaderSession.readingAvailable {
            guard let session = NFCTagReaderSession(pollingOption: [.iso14443, .iso15693], delegate: self, queue: nil) else {
                finishFailure("NFC-Tag-Session konnte nicht gestartet werden")
                return
            }
            session.alertMessage = "iPhone an TIMEPAY-Tag halten"
            tagSession = session
            session.begin()
        } else {
            let session = NFCNDEFReaderSession(delegate: self, queue: nil, invalidateAfterFirstRead: true)
            session.alertMessage = "iPhone an TIMEPAY-Tag halten"
            ndefSession = session
            session.begin()
        }
    }

    func stop() {
        tagSession?.invalidate()
        ndefSession?.invalidate()
        tagSession = nil
        ndefSession = nil
        isScanning = false
    }

    private func finishSuccess(uid: String, amountHint: Int?) {
        isScanning = false
        tagSession?.invalidate()
        ndefSession?.invalidate()
        tagSession = nil
        ndefSession = nil
        delegate?.nfcScannerDidRead(tagUid: uid, amountHint: amountHint)
    }

    private func finishFailure(_ message: String) {
        isScanning = false
        lastError = message
        delegate?.nfcScannerDidFail(message: message)
    }
}

extension CoreNFCPaymentScanner: NFCTagReaderSessionDelegate {
    nonisolated func tagReaderSessionDidBecomeActive(_ session: NFCTagReaderSession) {}

    nonisolated func tagReaderSession(_ session: NFCTagReaderSession, didInvalidateWithError error: Error) {
        Task { @MainActor in
            self.isScanning = false
            let ns = error as NSError
            // User cancel
            if ns.code == 200 { return }
            self.finishFailure(error.localizedDescription)
        }
    }

    nonisolated func tagReaderSession(_ session: NFCTagReaderSession, didDetect tags: [NFCTag]) {
        guard let first = tags.first else { return }
        session.connect(to: first) { error in
            if let error {
                session.invalidate(errorMessage: error.localizedDescription)
                return
            }

            let uid: String
            switch first {
            case .miFare(let tag):
                uid = tag.identifier.map { String(format: "%02X", $0) }.joined()
            case .iso15693(let tag):
                uid = tag.identifier.map { String(format: "%02X", $0) }.joined()
            case .iso7816(let tag):
                uid = tag.identifier.map { String(format: "%02X", $0) }.joined()
            case .feliCa(let tag):
                uid = tag.currentIDm.map { String(format: "%02X", $0) }.joined()
            @unknown default:
                uid = UUID().uuidString
            }

            Task { @MainActor in
                session.alertMessage = "Tag erkannt"
                self.finishSuccess(uid: uid, amountHint: nil)
            }
        }
    }
}

extension CoreNFCPaymentScanner: NFCNDEFReaderSessionDelegate {
    nonisolated func readerSession(_ session: NFCNDEFReaderSession, didInvalidateWithError error: Error) {
        Task { @MainActor in
            self.isScanning = false
            let ns = error as NSError
            if ns.code == 200 { return }
            self.finishFailure(error.localizedDescription)
        }
    }

    nonisolated func readerSession(_ session: NFCNDEFReaderSession, didDetectNDEFs messages: [NFCNDEFMessage]) {
        var amountHint: Int?
        var uid = "ndef-\(UUID().uuidString.prefix(8))"

        for message in messages {
            for record in message.records {
                if let text = String(data: record.payload, encoding: .utf8) {
                    if let value = Self.parseAmount(from: text) {
                        amountHint = value
                    }
                    if text.lowercased().contains("tag=") {
                        uid = text
                    }
                }
            }
        }

        Task { @MainActor in
            session.alertMessage = "Tag erkannt"
            self.finishSuccess(uid: uid, amountHint: amountHint)
        }
    }

    nonisolated func readerSessionDidBecomeActive(_ session: NFCNDEFReaderSession) {}

    nonisolated private static func parseAmount(from text: String) -> Int? {
        // Supports payloads like "timepay:15" or "minutes=30"
        let lowered = text.lowercased()
        if let range = lowered.range(of: #"minutes=(\d+)"#, options: .regularExpression) {
            let digits = lowered[range].filter(\.isNumber)
            return Int(digits)
        }
        if let range = lowered.range(of: #"timepay:(\d+)"#, options: .regularExpression) {
            let digits = lowered[range].filter(\.isNumber)
            return Int(digits)
        }
        return nil
    }
}
