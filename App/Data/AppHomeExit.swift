import UIKit

enum PostPayDestination: String, CaseIterable, Identifiable {
    case stay
    case home
    case tiktok
    case instagram
    case youtube

    var id: String { rawValue }

    var title: String {
        switch self {
        case .stay: return "In TIMEPAY bleiben"
        case .home: return "Homebildschirm"
        case .tiktok: return "TikTok"
        case .instagram: return "Instagram"
        case .youtube: return "YouTube"
        }
    }

    var subtitle: String {
        switch self {
        case .stay: return "Pay schließen, App bleibt offen"
        case .home: return "Zurück zum SpringBoard"
        case .tiktok: return "Öffnet TikTok (falls installiert)"
        case .instagram: return "Öffnet Instagram (falls installiert)"
        case .youtube: return "Öffnet YouTube (falls installiert)"
        }
    }
}

enum AppHomeExit {
    /// Leave TIMEPAY after a successful payment (or stay if destination is `.stay`).
    @MainActor
    static func leaveAfterPay(destination raw: String) {
        let dest = PostPayDestination(rawValue: raw) ?? .stay
        switch dest {
        case .stay:
            return
        case .home:
            leaveToHomeScreen()
        case .tiktok:
            openApp(
                schemes: ["tiktok://", "snssdk1233://", "snssdk1180://", "musically://"],
                fallbackHome: true
            )
        case .instagram:
            openApp(schemes: ["instagram://"], fallbackHome: true)
        case .youtube:
            openApp(
                schemes: ["youtube://", "youtube://www.youtube.com", "http://www.youtube.com", "https://www.youtube.com"],
                fallbackHome: true
            )
        }
    }

    /// Leave TIMEPAY to the Home Screen (SpringBoard). Sideload-friendly; not App-Store-public API.
    @MainActor
    static func leaveToHomeScreen() {
        let selector = NSSelectorFromString("suspend")
        guard UIApplication.shared.responds(to: selector) else { return }
        UIApplication.shared.perform(selector)
    }

    @MainActor
    private static func openApp(schemes: [String], fallbackHome: Bool) {
        // Prefer canOpenURL when query schemes allow it; always attempt open as fallback.
        for scheme in schemes {
            guard let url = URL(string: scheme) else { continue }
            if UIApplication.shared.canOpenURL(url) {
                UIApplication.shared.open(url, options: [:]) { success in
                    if !success, fallbackHome {
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
                            leaveToHomeScreen()
                        }
                    }
                }
                return
            }
        }
        if let url = URL(string: schemes[0]) {
            UIApplication.shared.open(url, options: [:]) { success in
                if !success, fallbackHome {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
                        leaveToHomeScreen()
                    }
                }
            }
            return
        }
        if fallbackHome { leaveToHomeScreen() }
    }
}
