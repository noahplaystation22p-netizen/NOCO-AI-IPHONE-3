import ActivityKit
import Foundation

/// Live Activity while the wallet is frozen (only for freezes ≤ 4 hours).
struct FreezeAccountAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        var endDate: Date
        var reason: String
        var label: String
    }

    var reason: String
}
