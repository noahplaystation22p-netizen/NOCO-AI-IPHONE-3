import Foundation
import SwiftData
import SwiftUI

enum PayPhase: Equatable {
    case idle
    case detected
    case connecting
    case checking
    case processing
    case success
    case declined(String)
}

@MainActor
final class PaymentFlowModel: ObservableObject {
    @Published var phase: PayPhase = .idle
    @Published var amountMinutes: Int = 1
    @Published var lastResult: PaymentResult?
    @Published var isPresenting: Bool = false

    /// NFC / Shortcuts confirm sheet (Volume↑↑ → Face ID → pay).
    @Published var isVolumeConfirmPresenting: Bool = false
    @Published var volumeConfirmMinutes: Int = 1

    private var animationTask: Task<Void, Never>?

    func prepare(amount: Int) {
        amountMinutes = amount
        phase = .idle
        lastResult = nil
    }

    func presentVolumeConfirm(minutes: Int) {
        volumeConfirmMinutes = max(1, minutes)
        isVolumeConfirmPresenting = true
    }

    func dismissVolumeConfirm() {
        isVolumeConfirmPresenting = false
    }

    func runPayment(
        request: PaymentRequest,
        context: ModelContext,
        openUnlockShortcut: Bool
    ) {
        animationTask?.cancel()
        isPresenting = true
        amountMinutes = request.amountMinutes
        phase = .detected

        animationTask = Task { @MainActor in
            await sleepPhase(.connecting, 0.45)
            await sleepPhase(.checking, 0.55)
            await sleepPhase(.processing, 0.65)

            let gate = PaymentAuthorization.evaluatePayout(amountMinutes: request.amountMinutes, in: context)
            if !gate.allowed || gate.coolingWaitSeconds > 0 {
                // Cooling / hard blocks use the volume-confirm flow (Face ID + cooling UI).
                isPresenting = false
                presentVolumeConfirm(minutes: request.amountMinutes)
                return
            }

            let result = PaymentService.shared.attemptPayment(request, in: context)
            lastResult = result

            if result.success {
                phase = .success
                ActiveSessionStore.shared.start(minutes: request.amountMinutes)
                if PaymentService.shared.settings(in: context).soundEnabled {
                    PaymentSoundPlayer.shared.playSuccess()
                }
                if openUnlockShortcut,
                   PaymentService.shared.settings(in: context).opensUnlockShortcut {
                    try? await Task.sleep(nanoseconds: 700_000_000)
                    PaymentService.shared.openUnlockShortcut(forMinutes: request.amountMinutes, in: context)
                }
            } else {
                if PaymentService.shared.settings(in: context).soundEnabled {
                    PaymentSoundPlayer.shared.playDecline()
                }
                phase = .declined(result.message)
            }
        }
    }

    func dismiss() {
        animationTask?.cancel()
        isPresenting = false
        phase = .idle
    }

    private func sleepPhase(_ next: PayPhase, _ seconds: Double) async {
        guard !Task.isCancelled else { return }
        phase = next
        try? await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000))
    }
}
