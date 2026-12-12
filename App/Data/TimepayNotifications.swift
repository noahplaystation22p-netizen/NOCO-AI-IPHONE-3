import Foundation

extension Notification.Name {
    /// Posted after a completed freeze credits Freeze Bonus minutes (userInfo["minutes"]: Int).
    static let timepayFreezeBonusCredited = Notification.Name("timepay.freezeBonusCredited")
    /// Posted after a daily streak bonus is credited (userInfo minutes + days).
    static let timepayStreakCredited = Notification.Name("timepay.streakCredited")
}
