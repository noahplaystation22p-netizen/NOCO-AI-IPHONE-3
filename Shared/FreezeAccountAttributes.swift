import ActivityKit
import Foundation

/// Live Activity while the wallet is frozen (only for freezes ≤ 4 hours).
struct FreezeAccountAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        var endDate: Date
        var reason: String
        var label: String
        /// Expected Freeze Bonus after successful completion (0 = hide).
        var bonusMinutes: Int = 0
    }

    var reason: String
}
