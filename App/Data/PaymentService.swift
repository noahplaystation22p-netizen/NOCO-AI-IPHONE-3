import Foundation
import SwiftData
import UIKit

struct PaymentRequest: Equatable {
    var amountMinutes: Int
    var tagId: String? = nil
    var requestId: String? = nil
    var source: PaymentSource
}

struct PaymentResult: Equatable {
    var success: Bool
    var message: String
    var transactionId: UUID?
    var balanceAfter: Int
    var amountMinutes: Int
}

@MainActor
final class PaymentService {
    static let shared = PaymentService()

    private let debounceDefaultsKey = "timepay.debounce.map"

    func ensureSeedData(in context: ModelContext) {
        let wallet = fetchWallet(in: context)
        if wallet == nil {
            context.insert(WalletState(balanceMinutes: 60))
        }
        if let existing = fetchSettings(in: context) {
            // Migrate older installs that defaulted to 15-minute chunks.
            if existing.defaultPayMinutes >= 15 {
                existing.defaultPayMinutes = 1
            }
        } else {
            context.insert(AppSettings())
        }
        let activityCount = (try? context.fetchCount(FetchDescriptor<ActivityDefinition>())) ?? 0
        if activityCount == 0 {
            context.insert(ActivityDefinition(name: "Lernen", rewardMinutes: 15))
            context.insert(ActivityDefinition(name: "Sport", rewardMinutes: 20))
            context.insert(ActivityDefinition(name: "Zimmer aufräumen", rewardMinutes: 10))
        }
        try? context.save()
    }

    func balance(in context: ModelContext) -> Int {
        fetchWallet(in: context)?.balanceMinutes ?? 0
    }

    func settings(in context: ModelContext) -> AppSettings {
        if let existing = fetchSettings(in: context) { return existing }
        let created = AppSettings()
        context.insert(created)
        try? context.save()
        return created
    }

    @discardableResult
    func attemptPayment(_ request: PaymentRequest, in context: ModelContext) -> PaymentResult {
        let amount = request.amountMinutes
        guard amount > 0 else {
            return PaymentResult(success: false, message: "Ungültiger Betrag", transactionId: nil, balanceAfter: balance(in: context), amountMinutes: amount)
        }

        let settings = settings(in: context)
        if isDuplicate(request, debounceSeconds: settings.debounceSeconds) {
            return PaymentResult(
                success: false,
                message: "Doppelter Scan ignoriert",
                transactionId: nil,
                balanceAfter: balance(in: context),
                amountMinutes: amount
            )
        }

        guard let wallet = fetchWallet(in: context) else {
            return PaymentResult(success: false, message: "Kein Zeitkonto", transactionId: nil, balanceAfter: 0, amountMinutes: amount)
        }

        let tx = LedgerTransaction(
            kind: .debit,
            amountMinutes: amount,
            status: .pending,
            tagId: request.tagId,
            requestId: request.requestId ?? UUID().uuidString,
            source: request.source,
            note: "Zahlung \(amount) Min"
        )
        context.insert(tx)

        if wallet.balanceMinutes < amount {
            tx.status = TransactionStatus.failed.rawValue
            try? context.save()
            rememberDebounce(request)
            return PaymentResult(
                success: false,
                message: "Nicht genügend Guthaben",
                transactionId: tx.id,
                balanceAfter: wallet.balanceMinutes,
                amountMinutes: amount
            )
        }

        wallet.balanceMinutes -= amount
        wallet.updatedAt = .now
        tx.status = TransactionStatus.posted.rawValue
        try? context.save()
        rememberDebounce(request)

        return PaymentResult(
            success: true,
            message: "Zahlung erfolgreich",
            transactionId: tx.id,
            balanceAfter: wallet.balanceMinutes,
            amountMinutes: amount
        )
    }

    @discardableResult
    func credit(amountMinutes: Int, note: String, in context: ModelContext) -> PaymentResult {
        guard amountMinutes > 0, let wallet = fetchWallet(in: context) else {
            return PaymentResult(success: false, message: "Aufstocken fehlgeschlagen", transactionId: nil, balanceAfter: balance(in: context), amountMinutes: amountMinutes)
        }
        let tx = LedgerTransaction(
            kind: .credit,
            amountMinutes: amountMinutes,
            status: .posted,
            source: .manual,
            note: note
        )
        context.insert(tx)
        wallet.balanceMinutes += amountMinutes
        wallet.updatedAt = .now
        try? context.save()
        return PaymentResult(
            success: true,
            message: "+\(amountMinutes) Min",
            transactionId: tx.id,
            balanceAfter: wallet.balanceMinutes,
            amountMinutes: amountMinutes
        )
    }

    func recentTransactions(in context: ModelContext, limit: Int = 20) -> [LedgerTransaction] {
        var descriptor = FetchDescriptor<LedgerTransaction>(
            sortBy: [SortDescriptor(\.createdAt, order: .reverse)]
        )
        descriptor.fetchLimit = limit
        return (try? context.fetch(descriptor)) ?? []
    }

    func openUnlockShortcut(named name: String) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let encoded = trimmed.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? trimmed
        // x-callback runs the shortcut with less Shortcuts UI when possible.
        let candidates = [
            "shortcuts://x-callback-url/run-shortcut?name=\(encoded)",
            "shortcuts://run-shortcut?name=\(encoded)"
        ]
        for candidate in candidates {
            if let url = URL(string: candidate) {
                UIApplication.shared.open(url)
                return
            }
        }
    }

    // MARK: - Private

    private func fetchWallet(in context: ModelContext) -> WalletState? {
        let descriptor = FetchDescriptor<WalletState>()
        return try? context.fetch(descriptor).first
    }

    private func fetchSettings(in context: ModelContext) -> AppSettings? {
        let descriptor = FetchDescriptor<AppSettings>()
        return try? context.fetch(descriptor).first
    }

    private func isDuplicate(_ request: PaymentRequest, debounceSeconds: Int) -> Bool {
        let key = debounceKey(for: request)
        let map = UserDefaults.standard.dictionary(forKey: debounceDefaultsKey) as? [String: Double] ?? [:]
        if let last = map[key], Date().timeIntervalSince1970 - last < Double(debounceSeconds) {
            return true
        }
        return false
    }

    private func rememberDebounce(_ request: PaymentRequest) {
        let key = debounceKey(for: request)
        var map = UserDefaults.standard.dictionary(forKey: debounceDefaultsKey) as? [String: Double] ?? [:]
        map[key] = Date().timeIntervalSince1970
        // Prune old entries
        let cutoff = Date().timeIntervalSince1970 - 3600
        map = map.filter { $0.value >= cutoff }
        UserDefaults.standard.set(map, forKey: debounceDefaultsKey)
    }

    private func debounceKey(for request: PaymentRequest) -> String {
        if let requestId = request.requestId, !requestId.isEmpty {
            return "req:\(requestId)"
        }
        if let tagId = request.tagId, !tagId.isEmpty {
            return "tag:\(tagId):\(request.amountMinutes)"
        }
        return "amt:\(request.amountMinutes):\(request.source.rawValue)"
    }
}
