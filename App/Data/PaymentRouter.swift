import Foundation
import SwiftData
import SwiftUI

enum PayTriggerOrigin: Equatable {
    /// Home / Pay-Tab — may require in-app NFC gate.
    case inApp
    /// Tag already scanned in-app.
    case nfcScan
    /// Shortcuts / URL / external automation (valid NFC-style payment request).
    case shortcutOrURL
}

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
    @Published var pendingVolumeOrigin: PayTriggerOrigin = .inApp
    /// Dashboard presents `AccountFreezeGateSheet` while this is true, then calls `clearFreezeRequest()`.
    /// RootView should select the home tab so that sheet is on screen.
    @Published var wantsFreezeSheet = false
    /// RootView switches to Quests when true (e.g. Unbedingt chip on Home).
    @Published var wantsQuestsTab = false
    /// Dashboard presents `CreditView` while true.
    @Published var wantsCreditSheet = false
    /// Dashboard presents Zeitvertrag hub while true.
    @Published var wantsZeitvertragSheet = false
    /// Dashboard presents Life Garden hub while true.
    @Published var wantsLifeGardenSheet = false
    /// Root/Home presents NFC pay gate before volume confirm.
    @Published var wantsNFCPaySheet = false
    @Published var pendingNFCPayMinutes: Int = 1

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

    /// Bring Home to the front (e.g. smart-alert tap).
    func requestHomeTab() {
        NotificationCenter.default.post(name: .timepayPresentHome, object: nil)
    }

    func clearQuestsTabRequest() {
        wantsQuestsTab = false
    }

    func requestCredit() {
        wantsCreditSheet = true
        NotificationCenter.default.post(name: .timepayPresentCredit, object: nil)
    }

    func clearCreditRequest() {
        wantsCreditSheet = false
    }

    func requestZeitvertrag() {
        wantsZeitvertragSheet = true
        NotificationCenter.default.post(name: .timepayPresentZeitvertrag, object: nil)
    }

    func clearZeitvertragRequest() {
        wantsZeitvertragSheet = false
    }

    func requestLifeGarden() {
        wantsLifeGardenSheet = true
        NotificationCenter.default.post(name: .timepayPresentLifeGarden, object: nil)
    }

    func clearLifeGardenRequest() {
        wantsLifeGardenSheet = false
    }

    func clearNFCPayRequest() {
        wantsNFCPaySheet = false
    }

    private func requireNFCForPayment() -> Bool {
        guard let modelContext else { return false }
        return PaymentService.shared.settings(in: modelContext).requireNFCForPayment
    }

    /// Preferred payment path: open confirm animation, wait for Volume↑↑ + Face ID.
    /// In-app triggers honor „Zahlungen nur mit NFC“; NFC scan / Shortcuts bypass the gate.
    func presentVolumeConfirm(minutes: Int, origin: PayTriggerOrigin = .inApp) {
        let mins = max(1, minutes)
        if origin == .inApp, requireNFCForPayment() {
            pendingNFCPayMinutes = mins
            wantsNFCPaySheet = true
            NotificationCenter.default.post(name: .timepayPresentNFCPay, object: nil)
            return
        }

        guard let flow else {
            pendingVolumeMinutes = mins
            pendingVolumeOrigin = origin
            return
        }
        // Allow back-to-back pays: dismiss stuck sheet, then present again.
        if flow.isVolumeConfirmPresenting || flow.isPresenting {
            flow.dismissVolumeConfirm()
            flow.dismiss()
            pendingVolumeMinutes = mins
            pendingVolumeOrigin = origin
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: 380_000_000)
                flush()
            }
            return
        }
        pendingVolumeMinutes = mins
        pendingVolumeOrigin = origin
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
