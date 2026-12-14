import Foundation
import SwiftData

/// Connects Core NFC callbacks to the volume-confirm payment pipeline.
@MainActor
final class NFCBridge: CoreNFCPaymentScannerDelegate {
    static let shared = NFCBridge()

    private weak var flow: PaymentFlowModel?
    private var context: ModelContext?
    private var defaultAmount: Int = 1

    func attach(flow: PaymentFlowModel, context: ModelContext) {
        self.flow = flow
        self.context = context
        self.defaultAmount = PaymentService.shared.settings(in: context).defaultPayMinutes
    }

    func nfcScannerDidRead(tagUid: String, amountHint: Int?) {
        guard let context else { return }

        let bindings = (try? context.fetch(FetchDescriptor<NFCTagBinding>())) ?? []
        let binding = bindings.first { $0.tagUid.caseInsensitiveCompare(tagUid) == .orderedSame }
        let amount = amountHint ?? binding?.amountMinutes ?? defaultAmount

        PaymentRouter.shared.presentVolumeConfirm(minutes: amount, origin: .nfcScan)
    }

    func nfcScannerDidFail(message: String) {
        flow?.phase = .declined(message)
        flow?.isPresenting = true
    }

    func nfcScannerDidBecomeUnavailable(message: String) {
        flow?.phase = .declined(message)
        flow?.isPresenting = true
    }
}
