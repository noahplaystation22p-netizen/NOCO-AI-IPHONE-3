import UIKit

enum AppHomeExit {
    /// Leave TIMEPAY to the Home Screen (SpringBoard). Sideload-friendly; not App-Store-public API.
    @MainActor
    static func leaveToHomeScreen() {
        let selector = NSSelectorFromString("suspend")
        guard UIApplication.shared.responds(to: selector) else { return }
        UIApplication.shared.perform(selector)
    }
}
