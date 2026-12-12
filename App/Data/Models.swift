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
    /// Visual card number (spaces ok), persisted for wallet look.
    var cardNumber: String = ""

    init(balanceMinutes: Int = 0, cardNumber: String = "") {
        self.balanceMinutes = balanceMinutes
        self.updatedAt = .now
        self.cardNumber = cardNumber.isEmpty ? Self.makeCardNumber() : cardNumber
    }

    static func makeCardNumber() -> String {
        let parts = (0..<4).map { _ in String(format: "%04d", Int.random(in: 1000...9999)) }
        return parts.joined(separator: " ")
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
    /// 1-minute unlock shortcut (legacy field name kept for migration).
    var unlockShortcutName: String
    var unlockShortcut5Min: String = ""
    var unlockShortcut10Min: String = ""
    /// Jomo/Screen-Time lock shortcut — runs on Storno (and optional natural end).
    var lockShortcutName: String = ""
    /// If false, TIMEPAY only debits; put Unlock in the same Shortcuts-Automation (faster, no second Shortcuts hop).
    var opensUnlockShortcut: Bool = true
    /// Show „Wie funktioniert TIMEPAY?“ each time the app launches.
    var showHowStoryOnLaunch: Bool = true
    var debounceSeconds: Int
    /// Minutes spent today (resets when dayKey changes).
    var dailySpentMinutes: Int = 0
    /// Calendar day key `yyyy-MM-dd` for the spent counter.
    var dailySpentDayKey: String = ""
    /// Max seconds between the two volume presses (default 0.9 = comfortable).
    var volumeDoubleWindow: Double = 0.9

    init(
        dailyLimitMinutes: Int = 180,
        defaultPayMinutes: Int = 1,
        soundEnabled: Bool = true,
        unlockShortcutName: String = "",
        unlockShortcut5Min: String = "",
        unlockShortcut10Min: String = "",
        lockShortcutName: String = "",
        opensUnlockShortcut: Bool = true,
        showHowStoryOnLaunch: Bool = true,
        debounceSeconds: Int = 3,
        dailySpentMinutes: Int = 0,
        dailySpentDayKey: String = "",
        volumeDoubleWindow: Double = 0.9
    ) {
        self.dailyLimitMinutes = dailyLimitMinutes
        self.defaultPayMinutes = defaultPayMinutes
        self.soundEnabled = soundEnabled
        self.unlockShortcutName = unlockShortcutName
        self.unlockShortcut5Min = unlockShortcut5Min
        self.unlockShortcut10Min = unlockShortcut10Min
        self.lockShortcutName = lockShortcutName
        self.opensUnlockShortcut = opensUnlockShortcut
        self.showHowStoryOnLaunch = showHowStoryOnLaunch
        self.debounceSeconds = debounceSeconds
        self.dailySpentMinutes = dailySpentMinutes
        self.dailySpentDayKey = dailySpentDayKey
        self.volumeDoubleWindow = volumeDoubleWindow
    }

    func unlockShortcut(forMinutes minutes: Int) -> String {
        switch minutes {
        case 5: return unlockShortcut5Min
        case 10: return unlockShortcut10Min
        default: return unlockShortcutName
        }
    }
}
