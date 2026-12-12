import Foundation
import SwiftData
import UIKit
import WidgetKit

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
        if let wallet = fetchWallet(in: context) {
            if wallet.cardNumber.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                wallet.cardNumber = WalletState.makeCardNumber()
            }
        } else {
            context.insert(WalletState(balanceMinutes: 60))
        }
        if let existing = fetchSettings(in: context) {
            // Migrate older installs that defaulted to 15-minute chunks.
            if existing.defaultPayMinutes >= 15 {
                existing.defaultPayMinutes = 1
            }
            // Clear placeholder that never existed as a real Shortcuts name.
            if existing.unlockShortcutName == "TIMEPAY-Unlock" {
                existing.unlockShortcutName = ""
            }
            // Older default (10s) blocked rapid re-pays — tighten.
            if existing.debounceSeconds >= 10 {
                existing.debounceSeconds = 3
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
        syncSharedBalance(in: context)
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
        refreshDailyLimitIfNeeded(settings)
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

        let remainingToday = max(0, settings.dailyLimitMinutes - settings.dailySpentMinutes)
        if amount > remainingToday {
            tx.status = TransactionStatus.failed.rawValue
            try? context.save()
            rememberDebounce(request)
            return PaymentResult(
                success: false,
                message: "Tageslimit erreicht (\(settings.dailySpentMinutes)/\(settings.dailyLimitMinutes) Min)",
                transactionId: tx.id,
                balanceAfter: wallet.balanceMinutes,
                amountMinutes: amount
            )
        }

        wallet.balanceMinutes -= amount
        wallet.updatedAt = .now
        settings.dailySpentMinutes += amount
        tx.status = TransactionStatus.posted.rawValue
        try? context.save()
        rememberDebounce(request)
        syncSharedBalance(wallet.balanceMinutes)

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
        syncSharedBalance(wallet.balanceMinutes)
        return PaymentResult(
            success: true,
            message: "+\(amountMinutes) Min",
            transactionId: tx.id,
            balanceAfter: wallet.balanceMinutes,
            amountMinutes: amountMinutes
        )
    }

    /// Refund unused session minutes (floor already applied by caller). Also frees daily limit.
    @discardableResult
    func creditStorno(amountMinutes: Int, in context: ModelContext) -> PaymentResult {
        guard amountMinutes > 0, let wallet = fetchWallet(in: context) else {
            return PaymentResult(success: false, message: "Storno fehlgeschlagen", transactionId: nil, balanceAfter: balance(in: context), amountMinutes: amountMinutes)
        }
        let settings = settings(in: context)
        refreshDailyLimitIfNeeded(settings)
        let tx = LedgerTransaction(
            kind: .credit,
            amountMinutes: amountMinutes,
            status: .posted,
            source: .manual,
            note: "Storno Restzeit (\(amountMinutes) Min)"
        )
        context.insert(tx)
        wallet.balanceMinutes += amountMinutes
        wallet.updatedAt = .now
        settings.dailySpentMinutes = max(0, settings.dailySpentMinutes - amountMinutes)
        try? context.save()
        syncSharedBalance(wallet.balanceMinutes)
        return PaymentResult(
            success: true,
            message: "Storno +\(amountMinutes) Min",
            transactionId: tx.id,
            balanceAfter: wallet.balanceMinutes,
            amountMinutes: amountMinutes
        )
    }

    func syncSharedBalance(_ minutes: Int? = nil, in context: ModelContext? = nil) {
        let value = minutes ?? (context.map { balance(in: $0) } ?? TimepaySharedStore.balanceMinutes)
        TimepaySharedStore.balanceMinutes = value
        WidgetCenter.shared.reloadAllTimelines()
    }

    func isTopUpLocked(in context: ModelContext) -> Bool {
        let s = settings(in: context)
        if s.topUpDisabled, s.topUpLockedUntil > 0, Date().timeIntervalSince1970 >= s.topUpLockedUntil {
            // Lock expired — allow enabling again from settings, keep flag until user turns on.
            return false
        }
        return s.isTopUpLocked
    }

    func lockTopUp(for duration: TopUpLockDuration, in context: ModelContext) {
        let s = settings(in: context)
        s.topUpDisabled = true
        s.topUpLockedUntil = Date().timeIntervalSince1970 + duration.seconds
        try? context.save()
    }

    /// Only clears the commitment lock after hard Reset — not a normal toggle.
    func factoryClearTopUpLock(in context: ModelContext) {
        let s = settings(in: context)
        s.topUpDisabled = false
        s.topUpLockedUntil = 0
        try? context.save()
    }

    func enableTopUpIfAllowed(in context: ModelContext) -> Bool {
        let s = settings(in: context)
        if s.topUpDisabled {
            if s.topUpLockedUntil > 0, Date().timeIntervalSince1970 >= s.topUpLockedUntil {
                s.topUpDisabled = false
                s.topUpLockedUntil = 0
                try? context.save()
                return true
            }
            return false
        }
        return true
    }

    func recentTransactions(in context: ModelContext, limit: Int = 20) -> [LedgerTransaction] {
        var descriptor = FetchDescriptor<LedgerTransaction>(
            sortBy: [SortDescriptor(\.createdAt, order: .reverse)]
        )
        descriptor.fetchLimit = limit
        return (try? context.fetch(descriptor)) ?? []
    }

    /// Resolves pasted name or `shortcuts://…?name=` / iCloud share text into a shortcut name.
    static func resolveShortcutName(from raw: String) -> String {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return "" }

        if let url = URL(string: trimmed),
           let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems,
           let name = items.first(where: { $0.name == "name" })?.value,
           !name.isEmpty {
            return name.removingPercentEncoding ?? name
        }

        // Paste like: shortcuts://run-shortcut?name=Meine%20Regel
        if let range = trimmed.range(of: "name=", options: .caseInsensitive) {
            let after = String(trimmed[range.upperBound...])
            let value = after.split(separator: "&").first.map(String.init) ?? after
            let decoded = value.removingPercentEncoding ?? value
            if !decoded.isEmpty { return decoded }
        }

        return trimmed
    }

    func unlockShortcutName(forMinutes minutes: Int, in context: ModelContext) -> String {
        let settings = settings(in: context)
        let raw = settings.unlockShortcut(forMinutes: minutes)
        let resolved = Self.resolveShortcutName(from: raw)
        if !resolved.isEmpty { return resolved }
        // Fallback: 5/10 use 1-min shortcut if not set separately.
        return Self.resolveShortcutName(from: settings.unlockShortcutName)
    }

    enum ShortcutLaunchResult: Equatable {
        case launched
        case skippedDisabled
        case missingName
        case failedURL
    }

    @discardableResult
    func openUnlockShortcut(forMinutes minutes: Int, in context: ModelContext) -> ShortcutLaunchResult {
        let settings = settings(in: context)
        guard settings.opensUnlockShortcut else { return .skippedDisabled }
        return openShortcut(named: unlockShortcutName(forMinutes: minutes, in: context), returnToHome: true)
    }

    @discardableResult
    func openUnlockShortcut(named name: String) -> ShortcutLaunchResult {
        openShortcut(named: name, returnToHome: true)
    }

    @discardableResult
    func openLockShortcut(in context: ModelContext) -> ShortcutLaunchResult {
        let name = Self.resolveShortcutName(from: settings(in: context).lockShortcutName)
        return openShortcut(named: name, returnToHome: true)
    }

    /// Runs a Shortcuts.app shortcut via x-callback and bounces back so Shortcuts doesn’t stay open.
    @discardableResult
    func openShortcut(named name: String, returnToHome: Bool) -> ShortcutLaunchResult {
        let resolved = Self.resolveShortcutName(from: name)
        guard !resolved.isEmpty else { return .missingName }
        let encoded = resolved.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? resolved
        if returnToHome {
            let back = "timepay://home".addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? "timepay://home"
            let err = "timepay://shortcut-error".addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed)
                ?? "timepay://shortcut-error"
            let urlString =
                "shortcuts://x-callback-url/run-shortcut?name=\(encoded)&x-success=\(back)&x-cancel=\(back)&x-error=\(err)"
            guard let url = URL(string: urlString) else { return .failedURL }
            UIApplication.shared.open(url)
            return .launched
        } else {
            let urlString = "shortcuts://run-shortcut?name=\(encoded)"
            guard let url = URL(string: urlString) else { return .failedURL }
            UIApplication.shared.open(url)
            return .launched
        }
    }

    func cardNumber(in context: ModelContext) -> String {
        if let wallet = fetchWallet(in: context) {
            if wallet.cardNumber.isEmpty {
                wallet.cardNumber = WalletState.makeCardNumber()
                try? context.save()
            }
            return wallet.cardNumber
        }
        return WalletState.makeCardNumber()
    }

    /// Resets daily spent counter at local midnight.
    func refreshDailyLimitIfNeeded(_ settings: AppSettings) {
        let key = Self.dayKey(for: Date())
        if settings.dailySpentDayKey != key {
            settings.dailySpentDayKey = key
            settings.dailySpentMinutes = 0
        }
    }

    func todaySpent(in context: ModelContext) -> Int {
        let s = settings(in: context)
        refreshDailyLimitIfNeeded(s)
        try? context.save()
        return s.dailySpentMinutes
    }

    func dailyRemaining(in context: ModelContext) -> Int {
        let s = settings(in: context)
        refreshDailyLimitIfNeeded(s)
        return max(0, s.dailyLimitMinutes - s.dailySpentMinutes)
    }

    static func dayKey(for date: Date) -> String {
        let f = DateFormatter()
        f.calendar = Calendar.current
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = .current
        f.dateFormat = "yyyy-MM-dd"
        return f.string(from: date)
    }

    func openShortcutsApp() {
        if let url = URL(string: "shortcuts://") {
            UIApplication.shared.open(url)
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
