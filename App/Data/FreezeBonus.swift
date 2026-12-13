import Foundation

/// Freeze Bonus: floor(5 % of completed freeze minutes), capped at 10.
/// No artificial minimum — short freezes that don't reach a full bonus minute credit 0.
enum FreezeBonus {
    static let maxMinutes = 10
    static let rate = 0.05

    /// First duration (minutes) that yields at least 1 bonus minute: 20.
    static var minimumDurationForAnyBonusMinutes: Int { Int(ceil(1.0 / rate)) }

    /// - Parameter durationSeconds: Actual completed freeze length from stored start→end.
    static func minutes(forDurationSeconds durationSeconds: TimeInterval) -> Int {
        let durationMinutes = Int(floor(max(0, durationSeconds) / 60.0))
        guard durationMinutes > 0 else { return 0 }
        let raw = Int(floor(Double(durationMinutes) * rate))
        return min(maxMinutes, max(0, raw))
    }

    static func requestId(freezeId: String) -> String {
        "freeze-bonus-\(freezeId)"
    }
}

struct FreezeSettlement {
    var cleared: Bool
    var bonusMinutes: Int
    var credited: Bool
    var message: String

    static let none = FreezeSettlement(cleared: false, bonusMinutes: 0, credited: false, message: "")
}
