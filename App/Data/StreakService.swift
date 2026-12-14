import Foundation
import SwiftData

struct StreakSettlement {
    var awarded: Bool
    var streakDays: Int
    var bonusMinutes: Int
    var message: String

    static let none = StreakSettlement(awarded: false, streakDays: 0, bonusMinutes: 0, message: "")
}

/// Daily streak: all required quests done + daily limit respected → +N Min (N = streak day, max 10).
@MainActor
enum StreakService {
    static let maxDailyBonus = 10

    static func bonusMinutes(forStreakDays days: Int) -> Int {
        min(maxDailyBonus, max(1, days))
    }

    /// Whether today’s duties (required quests in active groups) are complete.
    static func allDutiesDone(in context: ModelContext) -> Bool {
        let engine = QuestRewardEngine.shared
        let day = QuestDay.key(in: context)
        let groups = engine.activeGroups(in: context)
        guard !groups.isEmpty else { return false }

        var anyDuty = false
        for group in groups {
            let goals = engine.goals(for: group.id, in: context)
            let required = goals.filter { !$0.isOptional && $0.isEnabled }
            let duties = required.isEmpty ? goals.filter(\.isEnabled) : required
            guard !duties.isEmpty else { continue }
            anyDuty = true
            for goal in duties {
                if !engine.isGoalDone(goal.id, dayKey: day, in: context) {
                    return false
                }
            }
        }
        return anyDuty
    }

    static func limitRespected(in context: ModelContext) -> Bool {
        let s = PaymentService.shared.settings(in: context)
        PaymentService.shared.refreshDailyLimitIfNeeded(s)
        return s.dailySpentMinutes <= s.effectiveDailyLimit()
    }

    /// Call after quest completion / on appear. Credits at most once per quest-day.
    @discardableResult
    static func evaluateAndCreditIfNeeded(in context: ModelContext) -> StreakSettlement {
        let s = PaymentService.shared.settings(in: context)
        guard s.streakEnabled else { return .none }

        let day = QuestDay.key(in: context)
        if s.streakLastPaidDayKey == day {
            return StreakSettlement(
                awarded: false,
                streakDays: s.streakCount,
                bonusMinutes: 0,
                message: "Streak heute schon gutgeschrieben"
            )
        }

        guard allDutiesDone(in: context) else { return .none }
        guard limitRespected(in: context) else { return .none }

        let resetHour = s.questDayResetHour
        let previous = previousDayKey(before: day, resetHour: resetHour)
        if s.streakLastDayKey == previous {
            s.streakCount = max(1, s.streakCount + 1)
        } else if s.streakLastDayKey == day {
            s.streakCount = max(1, s.streakCount)
        } else {
            s.streakCount = 1
        }
        s.streakLastDayKey = day

        let bonus = bonusMinutes(forStreakDays: s.streakCount)
        let req = "streak-\(day)"
        let result = PaymentService.shared.credit(
            amountMinutes: bonus,
            note: "Streak Tag \(s.streakCount) (+\(bonus) Min)",
            requestId: req,
            in: context
        )
        if result.success {
            s.streakLastPaidDayKey = day
            appendStreakHistory(day, settings: s)
            try? context.save()
            PaymentService.shared.syncSharedBalance(streak: s.streakCount, in: context)
            if result.amountMinutes > 0 {
                NotificationCenter.default.post(
                    name: .timepayStreakCredited,
                    object: nil,
                    userInfo: ["minutes": bonus, "days": s.streakCount]
                )
                return StreakSettlement(
                    awarded: true,
                    streakDays: s.streakCount,
                    bonusMinutes: bonus,
                    message: result.message
                )
            }
        }
        try? context.save()
        return .none
    }

    static func previousDayKey(before dayKey: String, resetHour: Int) -> String {
        let parts = dayKey.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return "" }
        var cal = Calendar.current
        cal.timeZone = .current
        var comps = DateComponents()
        comps.year = parts[0]
        comps.month = parts[1]
        comps.day = parts[2]
        comps.hour = resetHour
        guard let date = cal.date(from: comps),
              let prev = cal.date(byAdding: .day, value: -1, to: date) else { return "" }
        return AppDayClock.dayKey(for: prev, resetHour: resetHour, calendar: cal)
    }

    /// Keeps the last 60 unique successful quest-day keys, oldest dropped first.
    static func appendStreakHistory(_ dayKey: String, settings: AppSettings) {
        guard !dayKey.isEmpty else { return }
        var keys = settings.streakHistoryCSV
            .split(separator: ",")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        if !keys.contains(dayKey) {
            keys.append(dayKey)
        }
        if keys.count > 60 {
            keys = Array(keys.suffix(60))
        }
        settings.streakHistoryCSV = keys.joined(separator: ",")
    }

    /// Last 7 quest-days, oldest first. `success` is a paid streak day.
    static func weekTimeline(in context: ModelContext) -> [(dayLabel: String, dayKey: String, success: Bool, isToday: Bool)] {
        let settings = PaymentService.shared.settings(in: context)
        let today = QuestDay.key(in: context)
        let history = Set(
            settings.streakHistoryCSV
                .split(separator: ",")
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                .filter { !$0.isEmpty }
        )
        var keys: [String] = []
        var cursor = today
        for _ in 0..<7 {
            if cursor.isEmpty { break }
            keys.append(cursor)
            cursor = previousDayKey(before: cursor, resetHour: settings.questDayResetHour)
        }
        return keys.reversed().map { key in
            let success = history.contains(key) || key == settings.streakLastPaidDayKey
            return (
                dayLabel: shortWeekdayLabel(dayKey: key),
                dayKey: key,
                success: success,
                isToday: key == today
            )
        }
    }

    /// Why today’s streak bonus is or isn’t protected.
    enum TodayProtection: Equatable {
        /// Bonus for this quest-day is already on the ledger.
        case protectedAwarded
        /// Required quests are still open.
        case dutiesIncomplete
        /// Daily spend is over the limit.
        case limitBroken
        /// Duties and limit are fine, but the bonus has not been credited yet.
        case readyNotYetPaid
    }

    static func todayProtectionStatus(in context: ModelContext) -> TodayProtection {
        let settings = PaymentService.shared.settings(in: context)
        let day = QuestDay.key(in: context)
        if settings.streakLastPaidDayKey == day {
            return .protectedAwarded
        }
        if !allDutiesDone(in: context) {
            return .dutiesIncomplete
        }
        if !limitRespected(in: context) {
            return .limitBroken
        }
        return .readyNotYetPaid
    }

    /// German short weekday from a `yyyy-MM-dd` quest-day key (Mo Di Mi …).
    static func shortWeekdayLabel(dayKey: String) -> String {
        let parts = dayKey.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return "·" }
        var comps = DateComponents()
        comps.year = parts[0]
        comps.month = parts[1]
        comps.day = parts[2]
        let calendar = Calendar.current
        guard let date = calendar.date(from: comps) else { return "·" }
        switch calendar.component(.weekday, from: date) {
        case 1: return "So"
        case 2: return "Mo"
        case 3: return "Di"
        case 4: return "Mi"
        case 5: return "Do"
        case 6: return "Fr"
        case 7: return "Sa"
        default: return "·"
        }
    }
}
