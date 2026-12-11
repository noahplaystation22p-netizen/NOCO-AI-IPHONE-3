import AppIntents
import SwiftData

struct PayScreenTimeIntent: AppIntent {
    static var title: LocalizedStringResource = "Pay Screen Time"
    static var description = IntentDescription("Debit TIMEPAY balance for screen-time unlock minutes.")
    static var openAppWhenRun: Bool = true

    @Parameter(title: "Minutes", default: 15)
    var minutes: Int

    @Parameter(title: "Tag ID", default: "")
    var tagId: String

    @Parameter(title: "Request ID", default: "")
    var requestId: String

    @MainActor
    func perform() async throws -> some IntentResult & ReturnsValue<Bool> & ProvidesDialog {
        let context = ModelContext(SharedModelContainer.shared)
        PaymentService.shared.ensureSeedData(in: context)

        let resolvedTag = tagId.isEmpty ? nil : tagId
        let resolvedRequest = requestId.isEmpty ? UUID().uuidString : requestId

        let request = PaymentRequest(
            amountMinutes: minutes,
            tagId: resolvedTag,
            requestId: resolvedRequest,
            source: .appIntent
        )

        let result = PaymentService.shared.attemptPayment(request, in: context)
        PaymentRouter.shared.presentExisting(request: request, result: result)

        if result.success {
            return .result(value: true, dialog: "Zahlung erfolgreich: \(minutes) Minuten.")
        }
        return .result(value: false, dialog: "\(result.message)")
    }
}

struct TIMEPAYAppShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: PayScreenTimeIntent(),
            phrases: [
                "Pay screen time with \(.applicationName)",
                "Zahlung mit \(.applicationName)"
            ],
            shortTitle: "Pay Screen Time",
            systemImageName: "wave.3.right"
        )
    }
}
