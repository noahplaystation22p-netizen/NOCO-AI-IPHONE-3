import Foundation

/// App Group bridge for Widget + Live Activity + main app.
enum TimepaySharedStore {
    static let suiteName = "group.com.timepay.app"

    private static var defaults: UserDefaults {
        UserDefaults(suiteName: suiteName) ?? .standard
    }

    static var balanceMinutes: Int {
        get { defaults.integer(forKey: "balanceMinutes") }
        set { defaults.set(newValue, forKey: "balanceMinutes"); defaults.synchronize() }
    }

    static var streakCount: Int {
        get { defaults.integer(forKey: "streakCount") }
        set { defaults.set(max(0, newValue), forKey: "streakCount"); defaults.synchronize() }
    }

    static var sessionEndDate: Date? {
        get {
            let t = defaults.double(forKey: "sessionEnd")
            return t > 0 ? Date(timeIntervalSince1970: t) : nil
        }
        set {
            if let newValue {
                defaults.set(newValue.timeIntervalSince1970, forKey: "sessionEnd")
            } else {
                defaults.removeObject(forKey: "sessionEnd")
            }
            defaults.synchronize()
        }
    }

    static var sessionMinutesPaid: Int {
        get { defaults.integer(forKey: "sessionMinutesPaid") }
        set { defaults.set(newValue, forKey: "sessionMinutesPaid"); defaults.synchronize() }
    }

    static var hasActiveSession: Bool {
        guard let end = sessionEndDate else { return false }
        return end > Date()
    }

    static func clearSession() {
        sessionEndDate = nil
        sessionMinutesPaid = 0
    }
}
