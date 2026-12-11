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
    @Published var amountMinutes: Int = 15
    @Published var lastResult: PaymentResult?
    @Published var isPresenting: Bool = false

    private var animationTask: Task<Void, Never>?

    func prepare(amount: Int) {
        amountMinutes = amount
        phase = .idle
        lastResult = nil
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

            let result = PaymentService.shared.attemptPayment(request, in: context)
            lastResult = result

            if result.success {
                phase = .success
                if PaymentService.shared.settings(in: context).soundEnabled {
                    PaymentSoundPlayer.shared.playSuccess()
                }
                if openUnlockShortcut {
                    let name = PaymentService.shared.settings(in: context).unlockShortcutName
                    // Brief delay so success UI is visible first
                    try? await Task.sleep(nanoseconds: 700_000_000)
                    PaymentService.shared.openUnlockShortcut(named: name)
                }
            } else {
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
