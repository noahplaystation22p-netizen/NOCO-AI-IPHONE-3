import Foundation

/// Freeze Bonus: 5 % of completed freeze duration (floor), clamped to 1…10 minutes.
enum FreezeBonus {
    static let minMinutes = 1
    static let maxMinutes = 10
    static let rate = 0.05

    /// - Parameter durationSeconds: Actual completed freeze length from stored start→end.
    static func minutes(forDurationSeconds durationSeconds: TimeInterval) -> Int {
        let durationMinutes = Int(floor(max(0, durationSeconds) / 60.0))
        guard durationMinutes > 0 else { return 0 }
        let raw = Int(floor(Double(durationMinutes) * rate))
        return min(maxMinutes, max(minMinutes, raw))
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
