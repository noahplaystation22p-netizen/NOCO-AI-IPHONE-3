import Foundation
import SwiftData

/// Recurring automatic freeze window (local calendar / timezone).
@Model
final class FreezeSchedule {
    @Attribute(.unique) var id: UUID
    var title: String
    /// Bitmask Sun=1 … Sat=64; same as GoalGroup.
    var weekdayMask: Int
    /// Minutes from local midnight [0, 1439].
    var startMinutes: Int
    /// Minutes from local midnight [0, 1439]. If < start, window crosses midnight.
    var endMinutes: Int
    var isEnabled: Bool
    var sortOrder: Int
    var createdAt: Date

    init(
        id: UUID = UUID(),
        title: String,
        weekdayMask: Int = 127,
        startMinutes: Int = 8 * 60,
        endMinutes: Int = 15 * 60,
        isEnabled: Bool = true,
        sortOrder: Int = 0,
        createdAt: Date = .now
    ) {
        self.id = id
        self.title = title
        self.weekdayMask = weekdayMask
        self.startMinutes = min(1439, max(0, startMinutes))
        self.endMinutes = min(1439, max(0, endMinutes))
        self.isEnabled = isEnabled
        self.sortOrder = sortOrder
        self.createdAt = createdAt
    }
}

/// Cooling wait for a pay amount bracket.
@Model
final class CoolingRule {
    @Attribute(.unique) var id: UUID
    var amountMinutes: Int
    var waitSeconds: Int
    var sortOrder: Int

    init(id: UUID = UUID(), amountMinutes: Int, waitSeconds: Int, sortOrder: Int = 0) {
        self.id = id
        self.amountMinutes = max(1, amountMinutes)
        self.waitSeconds = max(0, waitSeconds)
        self.sortOrder = sortOrder
    }
}

/// Reserved pay that is waiting out a cooling period (not yet final).
@Model
final class PendingCoolingPayment {
    @Attribute(.unique) var id: UUID
    var amountMinutes: Int
    var waitSeconds: Int
    /// Unix time when cooling started.
    var startedAt: Double
    /// Unix time when “Jetzt bezahlen” unlocks.
    var readyAt: Double
    var source: String
    var requestId: String
    /// `waiting` | `ready` | `cancelled` | `completed`
    var status: String
    var createdAt: Date

    init(
        id: UUID = UUID(),
        amountMinutes: Int,
        waitSeconds: Int,
        source: PaymentSource = .manual,
        requestId: String = UUID().uuidString,
        createdAt: Date = .now
    ) {
        self.id = id
        self.amountMinutes = amountMinutes
        self.waitSeconds = waitSeconds
        let now = Date().timeIntervalSince1970
        self.startedAt = now
        self.readyAt = now + Double(waitSeconds)
        self.source = source.rawValue
        self.requestId = requestId
        self.status = waitSeconds <= 0 ? "ready" : "waiting"
        self.createdAt = createdAt
    }

    var isActive: Bool { status == "waiting" || status == "ready" }

    var isReady: Bool {
        guard isActive else { return false }
        return Date().timeIntervalSince1970 >= readyAt
    }
}

enum CoolingWaitPreset: CaseIterable, Identifiable {
    case none, s10, s30, m1, m2, m5, m10, custom

    var id: String { label }

    var seconds: Int {
        switch self {
        case .none: return 0
        case .s10: return 10
        case .s30: return 30
        case .m1: return 60
        case .m2: return 120
        case .m5: return 300
        case .m10: return 600
        case .custom: return -1
        }
    }

    var label: String {
        switch self {
        case .none: return "Wartezeit: keine"
        case .s10: return "Wartezeit: 10 Sekunden"
        case .s30: return "Wartezeit: 30 Sekunden"
        case .m1: return "Wartezeit: 1 Minute"
        case .m2: return "Wartezeit: 2 Minuten"
        case .m5: return "Wartezeit: 5 Minuten"
        case .m10: return "Wartezeit: 10 Minuten"
        case .custom: return "Wartezeit: individuell"
        }
    }

    static func matching(seconds: Int) -> CoolingWaitPreset {
        allCases.first(where: { $0.seconds == seconds && $0 != .custom }) ?? (seconds == 0 ? .none : .custom)
    }
}
