import Foundation

/// Dynamic post-pay lock that escalates with payment frequency inside a window.
enum AdaptivePayLock {
    /// Default: 1st free, then 2 / 5 / 15 / 30 minutes.
    static let defaultStepsCSV = "0,120,300,900,1800"
    static let defaultWindowSeconds = 5 * 60
    static let maxSteps = 8
    static let maxStepSeconds = 24 * 3600
    static let maxWindowSeconds = 24 * 3600

    struct Status: Equatable {
        var enabled: Bool
        var lockedUntil: Date?
        var remainingSeconds: Int
        var strikeCount: Int
        var windowSeconds: Int
        var steps: [Int]
        var nextWaitSeconds: Int
        var message: String
    }

    static func parseSteps(_ csv: String) -> [Int] {
        let raw = csv
            .split(separator: ",")
            .compactMap { Int($0.trimmingCharacters(in: .whitespacesAndNewlines)) }
            .map { min(maxStepSeconds, max(0, $0)) }
        if raw.isEmpty { return parseSteps(defaultStepsCSV) }
        return Array(raw.prefix(maxSteps))
    }

    static func encodeSteps(_ steps: [Int]) -> String {
        let cleaned = steps
            .prefix(maxSteps)
            .map { min(maxStepSeconds, max(0, $0)) }
        if cleaned.isEmpty { return defaultStepsCSV }
        return cleaned.map(String.init).joined(separator: ",")
    }

    static func clampWindow(_ seconds: Int) -> Int {
        min(maxWindowSeconds, max(60, seconds))
    }

    /// Wait applied *after* a successful pay with the given new strike count.
    /// `steps[0]` = 1. Zahlung (meist 0). After the 1st pay, apply `steps[1]` before the 2nd, etc.
    /// Beyond the table, the last step repeats.
    static func waitAfterPay(strikeCount: Int, steps: [Int]) -> Int {
        guard strikeCount > 0, !steps.isEmpty else { return 0 }
        if strikeCount >= steps.count {
            return max(0, steps[steps.count - 1])
        }
        return max(0, steps[strikeCount])
    }

    static func nextWaitPreview(currentStrike: Int, steps: [Int]) -> Int {
        waitAfterPay(strikeCount: currentStrike + 1, steps: steps)
    }

    @discardableResult
    static func clearExpired(settings: AppSettings, now: Date = Date()) -> Bool {
        guard settings.adaptivePayLockUntil > 0,
              now.timeIntervalSince1970 >= settings.adaptivePayLockUntil else { return false }
        settings.adaptivePayLockUntil = 0
        return true
    }

    /// Reset strike if idle longer than the counting window.
    static func refreshWindow(settings: AppSettings, now: Date = Date()) {
        guard settings.adaptivePayLockEnabled else { return }
        let window = clampWindow(settings.adaptivePayWindowSeconds)
        let last = settings.adaptivePayLastPayAt
        if last <= 0 {
            settings.adaptivePayStrikeCount = 0
            return
        }
        if now.timeIntervalSince1970 - last >= Double(window) {
            settings.adaptivePayStrikeCount = 0
        }
    }

    static func status(settings: AppSettings, now: Date = Date()) -> Status {
        _ = clearExpired(settings: settings, now: now)
        refreshWindow(settings: settings, now: now)
        let steps = parseSteps(settings.adaptivePayEscalationCSV)
        let window = clampWindow(settings.adaptivePayWindowSeconds)
        let until: Date? = {
            guard settings.adaptivePayLockEnabled,
                  settings.adaptivePayLockUntil > now.timeIntervalSince1970 else { return nil }
            return Date(timeIntervalSince1970: settings.adaptivePayLockUntil)
        }()
        let remaining = until.map { max(0, Int(ceil($0.timeIntervalSince(now)))) } ?? 0
        let strike = max(0, settings.adaptivePayStrikeCount)
        let next = nextWaitPreview(currentStrike: strike, steps: steps)
        let message: String
        if let until, remaining > 0 {
            message = "Adaptive Sperre noch \(PaymentService.lockLabel(remaining)) (Stufe \(strike))"
            _ = until
        } else if settings.adaptivePayLockEnabled {
            message = strike > 0
                ? "Stufe \(strike) · nächste Sperre \(PaymentService.lockLabel(next))"
                : "Bereit · Fenster \(PaymentService.lockLabel(window))"
        } else {
            message = "Aus"
        }
        return Status(
            enabled: settings.adaptivePayLockEnabled,
            lockedUntil: remaining > 0 ? until : nil,
            remainingSeconds: remaining,
            strikeCount: strike,
            windowSeconds: window,
            steps: steps,
            nextWaitSeconds: next,
            message: message
        )
    }

    /// Call after a successful spendable pay. Sets adaptive lock for the next attempt.
    static func recordSuccessfulPay(settings: AppSettings, now: Date = Date()) {
        guard settings.adaptivePayLockEnabled else { return }
        refreshWindow(settings: settings, now: now)
        let steps = parseSteps(settings.adaptivePayEscalationCSV)
        let strike = max(0, settings.adaptivePayStrikeCount) + 1
        settings.adaptivePayStrikeCount = strike
        settings.adaptivePayLastPayAt = now.timeIntervalSince1970
        let wait = waitAfterPay(strikeCount: strike, steps: steps)
        if wait > 0 {
            settings.adaptivePayLockUntil = now.timeIntervalSince1970 + Double(wait)
        } else {
            settings.adaptivePayLockUntil = 0
        }
    }

    static func stepLabel(_ seconds: Int) -> String {
        if seconds == 0 { return "Keine" }
        return PaymentService.lockLabel(seconds)
    }
}
