import ActivityKit
import Foundation

/// Shared between app + Live Activity widget.
struct UnlockSessionAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        var endDate: Date
        var label: String
    }

    var minutesPaid: Int
}
