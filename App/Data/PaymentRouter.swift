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
    /// Dashboard presents `AccountFreezeGateSheet` while this is true, then calls `clearFreezeRequest()`.
    /// RootView should select the home tab so that sheet is on screen.
    @Published var wantsFreezeSheet = false
    /// RootView switches to Quests when true (e.g. Unbedingt chip on Home).
    @Published var wantsQuestsTab = false

    func attach(flow: PaymentFlowModel, context: ModelContext) {
        self.flow = flow
        self.modelContext = context
        flush()
    }

    /// Opens the app onto the freeze gate. Does not start a freeze — duration and reason stay in the sheet.
    func requestFreeze() {
        wantsFreezeSheet = true
        NotificationCenter.default.post(name: .timepayPresentAccountFreeze, object: nil)
    }

    func clearFreezeRequest() {
        wantsFreezeSheet = false
    }

    func requestQuestsTab() {
        wantsQuestsTab = true
        NotificationCenter.default.post(name: .timepayPresentQuestsTab, object: nil)
    }

    func clearQuestsTabRequest() {
        wantsQuestsTab = false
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
