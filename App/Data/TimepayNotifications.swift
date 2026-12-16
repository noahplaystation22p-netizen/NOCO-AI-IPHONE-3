import Foundation

extension Notification.Name {
    /// Posted after a completed freeze credits Freeze Bonus minutes (userInfo["minutes"]: Int).
    static let timepayFreezeBonusCredited = Notification.Name("timepay.freezeBonusCredited")
    /// Posted after a daily streak bonus is credited (userInfo minutes + days).
    static let timepayStreakCredited = Notification.Name("timepay.streakCredited")
    /// Posted when an App Intent asks the UI to present the account-freeze sheet.
    static let timepayPresentAccountFreeze = Notification.Name("timepay.presentAccountFreeze")
    /// Posted when Home/Unbedingt asks to switch to the Quests tab.
    static let timepayPresentQuestsTab = Notification.Name("timepay.presentQuestsTab")
    static let timepayPresentCredit = Notification.Name("timepay.presentCredit")
    static let timepayPresentNFCPay = Notification.Name("timepay.presentNFCPay")
    /// Posted after daily auto-donate succeeds (userInfo["minutes"]: Int).
    static let timepayAutoDonateCompleted = Notification.Name("timepay.autoDonateCompleted")
    static let timepayPresentZeitvertrag = Notification.Name("timepay.presentZeitvertrag")
    static let timepayPresentLifeGarden = Notification.Name("timepay.presentLifeGarden")
    static let timepayPresentHome = Notification.Name("timepay.presentHome")
    /// Unified toast: userInfo text (String), ok (Bool).
    static let timepayFeedbackToast = Notification.Name("timepay.feedbackToast")
}
