import Foundation
import SwiftData
import SwiftUI

/// Routes URL / Intent / NFC payment requests into the shared pay UI.
@MainActor
final class PaymentRouter: ObservableObject {
    static let shared = PaymentRouter()

    weak var flow: PaymentFlowModel?
    var modelContext: ModelContext?

    struct PendingDisplay: Equatable {
        var request: PaymentRequest
        var precomputed: PaymentResult?
        var openUnlockShortcut: Bool
    }

    @Published var pending: PendingDisplay?
    @Published var pendingVolumeMinutes: Int?

    func attach(flow: PaymentFlowModel, context: ModelContext) {
        self.flow = flow
        self.modelContext = context
        flush()
    }

    /// Preferred NFC path: open confirm animation, wait for Volume↑↑ + Face ID.
    func presentVolumeConfirm(minutes: Int) {
        let mins = max(1, minutes)
        guard let flow else {
            pendingVolumeMinutes = mins
            return
        }
        // Allow back-to-back pays: dismiss stuck sheet, then present again.
        if flow.isVolumeConfirmPresenting || flow.isPresenting {
            flow.dismissVolumeConfirm()
            flow.dismiss()
            pendingVolumeMinutes = mins
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: 380_000_000)
                flush()
            }
            return
        }
        pendingVolumeMinutes = mins
        flush()
    }

    /// Enqueue a payment that still needs ledger processing (legacy / in-app).
    func enqueue(_ request: PaymentRequest, openUnlockShortcut: Bool) {
        pending = PendingDisplay(request: request, precomputed: nil, openUnlockShortcut: openUnlockShortcut)
        flush()
    }

    /// Show animation for a payment already posted by an App Intent (no second debit).
    func presentExisting(request: PaymentRequest, result: PaymentResult) {
        pending = PendingDisplay(request: request, precomputed: result, openUnlockShortcut: false)
        flush()
    }

    func flush() {
        guard let flow else { return }

        if let minutes = pendingVolumeMinutes {
            pendingVolumeMinutes = nil
            flow.presentVolumeConfirm(minutes: minutes)
            return
        }

        guard let context = modelContext, let item = pending else { return }
        pending = nil

        if let precomputed = item.precomputed {
            flow.amountMinutes = item.request.amountMinutes
            flow.isPresenting = true
            flow.lastResult = precomputed
            flow.phase = .detected
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: 400_000_000)
                flow.phase = .connecting
                try? await Task.sleep(nanoseconds: 400_000_000)
                flow.phase = .checking
                try? await Task.sleep(nanoseconds: 400_000_000)
                flow.phase = .processing
                try? await Task.sleep(nanoseconds: 450_000_000)
                if precomputed.success {
                    flow.phase = .success
                    if PaymentService.shared.settings(in: context).soundEnabled {
                        PaymentSoundPlayer.shared.playSuccess()
                    }
                } else {
                    flow.phase = .declined(precomputed.message)
                }
            }
            return
        }

        flow.runPayment(
            request: item.request,
            context: context,
            openUnlockShortcut: item.openUnlockShortcut
        )
    }
}
