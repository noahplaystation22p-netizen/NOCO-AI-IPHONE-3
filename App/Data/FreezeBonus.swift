import Foundation

/// Freeze Bonus: 10 % of freeze minutes, max 10 Min **per calendar day**.
/// Multi-day freezes can earn up to 10 × days; two freezes on the same day still share that day's cap.
enum FreezeBonus {
    static let maxMinutesPerDay = 10
    static let rate = 0.10

    /// First duration (minutes) that yields at least 1 bonus minute: 10.
    static var minimumDurationForAnyBonusMinutes: Int { Int(ceil(1.0 / rate)) }

    /// Preview / settlement without daily ledger (uncapped by prior credits that day).
    /// Prefer `minutes(startedAt:until:alreadyCreditedByDay:)` when ledger is available.
    static func minutes(forDurationSeconds durationSeconds: TimeInterval) -> Int {
        let result = allocate(
            startedAt: Date(timeIntervalSince1970: 0),
            until: Date(timeIntervalSince1970: max(0, durationSeconds)),
            alreadyCreditedByDay: [:]
        )
        return result.total
    }

    /// Full allocation with per-day caps against prior credits.
    static func minutes(
        startedAt: Date,
        until: Date,
        alreadyCreditedByDay: [String: Int]
    ) -> (total: Int, byDay: [String: Int]) {
        allocate(startedAt: startedAt, until: until, alreadyCreditedByDay: alreadyCreditedByDay)
    }

    /// Convenience from unix freeze timestamps.
    static func minutes(
        startedAtUnix: Double,
        untilUnix: Double,
        alreadyCreditedByDay: [String: Int]
    ) -> (total: Int, byDay: [String: Int]) {
        allocate(
            startedAt: Date(timeIntervalSince1970: startedAtUnix),
            until: Date(timeIntervalSince1970: untilUnix),
            alreadyCreditedByDay: alreadyCreditedByDay
        )
    }

    static func requestId(freezeId: String) -> String {
        "freeze-bonus-\(freezeId)"
    }

    // MARK: - Day ledger CSV (`yyyy-MM-dd:mins,...`)

    static func parseDayLedger(_ csv: String) -> [String: Int] {
        var map: [String: Int] = [:]
        for part in csv.split(separator: ",") {
            let bits = part.split(separator: ":", maxSplits: 1).map(String.init)
            guard bits.count == 2, bits[0].count == 10, let mins = Int(bits[1]), mins > 0 else { continue }
            map[bits[0], default: 0] += mins
        }
        return map
    }

    static func encodeDayLedger(_ map: [String: Int], keepLastDays: Int = 60) -> String {
        let sorted = map
            .filter { $0.value > 0 }
            .sorted { $0.key < $1.key }
            .suffix(keepLastDays)
        return sorted.map { "\($0.key):\($0.value)" }.joined(separator: ",")
    }

    static func mergeDayLedger(_ csv: String, adding: [String: Int]) -> String {
        var map = parseDayLedger(csv)
        for (day, mins) in adding where mins > 0 {
            map[day, default: 0] += mins
        }
        return encodeDayLedger(map)
    }

    // MARK: - Internals

    private static func allocate(
        startedAt: Date,
        until: Date,
        alreadyCreditedByDay: [String: Int]
    ) -> (total: Int, byDay: [String: Int]) {
        let end = max(startedAt, until)
        let start = min(startedAt, until)
        let totalSeconds = end.timeIntervalSince(start)
        guard totalSeconds >= 60 else { return (0, [:]) }

        let cal = Calendar.current
        var dayCursor = cal.startOfDay(for: start)
        let lastDay = cal.startOfDay(for: end)
        var byDay: [String: Int] = [:]
        var total = 0

        while dayCursor <= lastDay {
            let nextDay = cal.date(byAdding: .day, value: 1, to: dayCursor) ?? dayCursor.addingTimeInterval(86_400)
            let overlapStart = max(start, dayCursor)
            let overlapEnd = min(end, nextDay)
            let overlap = overlapEnd.timeIntervalSince(overlapStart)
            if overlap >= 60 {
                let dayKey = dayKeyString(dayCursor, calendar: cal)
                let durationMinutes = Int(floor(overlap / 60.0))
                let raw = Int(floor(Double(durationMinutes) * rate))
                let already = alreadyCreditedByDay[dayKey, default: 0] + byDay[dayKey, default: 0]
                let room = max(0, maxMinutesPerDay - already)
                let credit = min(room, max(0, raw))
                if credit > 0 {
                    byDay[dayKey, default: 0] += credit
                    total += credit
                }
            }
            dayCursor = nextDay
        }
        return (total, byDay)
    }

    private static func dayKeyString(_ date: Date, calendar: Calendar) -> String {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }
}

struct FreezeSettlement {
    var cleared: Bool
    var bonusMinutes: Int
    var credited: Bool
    var message: String

    static let none = FreezeSettlement(cleared: false, bonusMinutes: 0, credited: false, message: "")
}
