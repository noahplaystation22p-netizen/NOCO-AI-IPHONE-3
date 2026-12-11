import Foundation
import SwiftData

enum TransactionKind: String, Codable {
    case credit
    case debit
}

enum TransactionStatus: String, Codable {
    case pending
    case posted
    case failed
}

enum PaymentSource: String, Codable {
    case coreNFC
    case appIntent
    case urlScheme
    case manual
}

@Model
final class WalletState {
    var balanceMinutes: Int
    var updatedAt: Date

    init(balanceMinutes: Int = 0) {
        self.balanceMinutes = balanceMinutes
        self.updatedAt = .now
    }
}

@Model
final class LedgerTransaction {
    @Attribute(.unique) var id: UUID
    var kind: String
    var amountMinutes: Int
    var status: String
    var tagId: String?
    var requestId: String?
    var source: String
    var note: String?
    var createdAt: Date

    init(
        id: UUID = UUID(),
        kind: TransactionKind,
        amountMinutes: Int,
        status: TransactionStatus,
        tagId: String? = nil,
        requestId: String? = nil,
        source: PaymentSource,
        note: String? = nil,
        createdAt: Date = .now
    ) {
        self.id = id
        self.kind = kind.rawValue
        self.amountMinutes = amountMinutes
        self.status = status.rawValue
        self.tagId = tagId
        self.requestId = requestId
        self.source = source.rawValue
        self.note = note
        self.createdAt = createdAt
    }

    var kindValue: TransactionKind { TransactionKind(rawValue: kind) ?? .debit }
    var statusValue: TransactionStatus { TransactionStatus(rawValue: status) ?? .failed }
}

@Model
final class ActivityDefinition {
    @Attribute(.unique) var id: UUID
    var name: String
    var rewardMinutes: Int
    var isEnabled: Bool
    var createdAt: Date

    init(id: UUID = UUID(), name: String, rewardMinutes: Int, isEnabled: Bool = true) {
        self.id = id
        self.name = name
        self.rewardMinutes = rewardMinutes
        self.isEnabled = isEnabled
        self.createdAt = .now
    }
}

@Model
final class NFCTagBinding {
    @Attribute(.unique) var tagUid: String
    var amountMinutes: Int
    var label: String
    var createdAt: Date

    init(tagUid: String, amountMinutes: Int, label: String) {
        self.tagUid = tagUid
        self.amountMinutes = amountMinutes
        self.label = label
        self.createdAt = .now
    }
}

@Model
final class AppSettings {
    var dailyLimitMinutes: Int
    var defaultPayMinutes: Int
    var soundEnabled: Bool
    var unlockShortcutName: String
    var debounceSeconds: Int

    init(
        dailyLimitMinutes: Int = 180,
        defaultPayMinutes: Int = 15,
        soundEnabled: Bool = true,
        unlockShortcutName: String = "TIMEPAY-Unlock",
        debounceSeconds: Int = 10
    ) {
        self.dailyLimitMinutes = dailyLimitMinutes
        self.defaultPayMinutes = defaultPayMinutes
        self.soundEnabled = soundEnabled
        self.unlockShortcutName = unlockShortcutName
        self.debounceSeconds = debounceSeconds
    }
}
