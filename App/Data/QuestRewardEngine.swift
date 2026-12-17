import Foundation
import SwiftData

struct QuestCompleteResult: Equatable {
    var success: Bool
    var message: String
    var minutesAwarded: Int
    var groupJustCompleted: Bool
}

@MainActor
enum QuestDay {
    static func key(in context: ModelContext, date: Date = .now) -> String {
        let hour = PaymentService.shared.settings(in: context).questDayResetHour
        return AppDayClock.dayKey(for: date, resetHour: hour)
    }

    static func key(for date: Date = .now, resetHour: Int = 0, calendar: Calendar = .current) -> String {
        AppDayClock.dayKey(for: date, resetHour: resetHour, calendar: calendar)
    }
}

/// Single source of truth for quest payouts — UI must not credit independently.
@MainActor
final class QuestRewardEngine {
    static let shared = QuestRewardEngine()

    /// Per-day done-goal cache so Home/Quests don't re-scan GoalCompletion on every body pass.
    private var doneGoalIdsByDay: [String: Set<UUID>] = [:]
    private var completionsByDay: [String: [GoalCompletion]] = [:]

    func invalidateCompletionCache(dayKey: String? = nil) {
        if let dayKey {
            doneGoalIdsByDay[dayKey] = nil
            completionsByDay[dayKey] = nil
        } else {
            doneGoalIdsByDay.removeAll(keepingCapacity: true)
            completionsByDay.removeAll(keepingCapacity: true)
        }
    }

    func activeGroups(in context: ModelContext, on date: Date = .now) -> [GoalGroup] {
        let all = (try? context.fetch(FetchDescriptor<GoalGroup>(sortBy: [SortDescriptor(\.sortOrder)]))) ?? []
        return all.filter { $0.isActive(on: date) }
    }

    func goals(for groupId: UUID, in context: ModelContext) -> [DailyGoal] {
        let all = (try? context.fetch(FetchDescriptor<DailyGoal>(sortBy: [SortDescriptor(\.sortOrder)]))) ?? []
        return all.filter { $0.groupId == groupId && $0.isEnabled }
    }

    func completions(dayKey: String, in context: ModelContext) -> [GoalCompletion] {
        if let cached = completionsByDay[dayKey] { return cached }
        let key = dayKey
        let predicate = #Predicate<GoalCompletion> { $0.dayKey == key }
        let fetched = (try? context.fetch(FetchDescriptor<GoalCompletion>(predicate: predicate))) ?? []
        completionsByDay[dayKey] = fetched
        doneGoalIdsByDay[dayKey] = Set(fetched.compactMap { row -> UUID? in
            guard row.kindValue == .task else { return nil }
            return row.goalId
        })
        return fetched
    }

    func isGoalDone(_ goalId: UUID, dayKey: String, in context: ModelContext) -> Bool {
        if let set = doneGoalIdsByDay[dayKey] {
            return set.contains(goalId)
        }
        _ = completions(dayKey: dayKey, in: context)
        return doneGoalIdsByDay[dayKey]?.contains(goalId) == true
    }

    func isGroupPaid(_ groupId: UUID, dayKey: String, in context: ModelContext) -> Bool {
        let key = GoalCompletion.groupKey(day: dayKey, groupId: groupId)
        return completion(for: key, in: context) != nil
    }

    func potentialMinutes(for group: GoalGroup, goals: [DailyGoal]) -> Int {
        switch group.rewardModeValue {
        case .perTask:
            return goals.filter(\.isEnabled).reduce(0) { $0 + $1.rewardMinutes }
        case .allRequired, .minimumCount:
            let optionals = goals.filter { $0.isOptional && $0.isEnabled }.reduce(0) { $0 + $1.rewardMinutes }
            return group.groupRewardMinutes + optionals
        }
    }

    /// Mark a goal done for today; awards task and/or group rewards as rules allow.
    @discardableResult
    func completeGoal(_ goal: DailyGoal, in context: ModelContext) -> QuestCompleteResult {
        let day = QuestDay.key(in: context)
        guard let group = fetchGroup(goal.groupId, in: context), group.isActive() else {
            return QuestCompleteResult(success: false, message: "Gruppe heute nicht aktiv", minutesAwarded: 0, groupJustCompleted: false)
        }
        guard goal.isEnabled else {
            return QuestCompleteResult(success: false, message: "Ziel deaktiviert", minutesAwarded: 0, groupJustCompleted: false)
        }

        let taskKey = GoalCompletion.taskKey(day: day, groupId: group.id, goalId: goal.id)
        if completion(for: taskKey, in: context) != nil {
            return QuestCompleteResult(success: false, message: "Heute schon erledigt", minutesAwarded: 0, groupJustCompleted: false)
        }

        var awarded = 0
        var messages: [String] = []

        // Always record task completion (even in group modes) so progress/history work.
        let taskMinutes: Int
        switch group.rewardModeValue {
        case .perTask:
            taskMinutes = goal.rewardMinutes
        case .allRequired, .minimumCount:
            // Optionals still pay individually; required tasks only mark progress.
            taskMinutes = goal.isOptional ? goal.rewardMinutes : 0
        }

        if taskMinutes > 0 {
            let credit = PaymentService.shared.credit(
                amountMinutes: taskMinutes,
                note: "Quest: \(goal.title)",
                autoSplit: .quest,
                in: context
            )
            guard credit.success else {
                return QuestCompleteResult(success: false, message: credit.message, minutesAwarded: 0, groupJustCompleted: false)
            }
            insertCompletion(
                key: taskKey,
                day: day,
                groupId: group.id,
                goalId: goal.id,
                kind: .task,
                minutes: taskMinutes,
                ledgerId: credit.transactionId,
                in: context
            )
            awarded += taskMinutes
            messages.append("+\(taskMinutes) Min · \(goal.title)")
        } else {
            insertCompletion(
                key: taskKey,
                day: day,
                groupId: group.id,
                goalId: goal.id,
                kind: .task,
                minutes: 0,
                ledgerId: nil,
                in: context
            )
            messages.append("\(goal.title) erledigt")
        }

        var groupJust = false
        if group.rewardModeValue != .perTask {
            let groupResult = tryAwardGroup(group, day: day, in: context)
            if groupResult.minutes > 0 {
                awarded += groupResult.minutes
                groupJust = true
                messages.append("Gruppe +\(groupResult.minutes) Min")
            }
        }

        invalidateCompletionCache(dayKey: day)
        try? context.save()

        let streak = StreakService.evaluateAndCreditIfNeeded(in: context)
        if streak.awarded {
            messages.append("Streak +\(streak.bonusMinutes) Min")
            awarded += streak.bonusMinutes
        }

        TimepayNotifier.rescheduleAllQuestReminders(in: context)

        return QuestCompleteResult(
            success: true,
            message: messages.joined(separator: " · "),
            minutesAwarded: awarded,
            groupJustCompleted: groupJust
        )
    }

    /// Undo a mistaken completion for today (claws back minutes if they were paid).
    @discardableResult
    func uncompleteGoal(_ goal: DailyGoal, in context: ModelContext) -> QuestCompleteResult {
        let day = QuestDay.key(in: context)
        let taskKey = GoalCompletion.taskKey(day: day, groupId: goal.groupId, goalId: goal.id)
        guard let taskDone = completion(for: taskKey, in: context) else {
            return QuestCompleteResult(success: false, message: "Nicht erledigt", minutesAwarded: 0, groupJustCompleted: false)
        }

        var clawed = 0
        if taskDone.minutesAwarded > 0 {
            let result = PaymentService.shared.clawback(
                amountMinutes: taskDone.minutesAwarded,
                note: "Quest-Rücknahme: \(goal.title)",
                in: context
            )
            clawed += result.amountMinutes
        }
        context.delete(taskDone)
        invalidateCompletionCache(dayKey: day)

        // If group payout no longer valid, reverse it.
        if let group = fetchGroup(goal.groupId, in: context), group.rewardModeValue != .perTask {
            let groupKey = GoalCompletion.groupKey(day: day, groupId: group.id)
            if let groupDone = completion(for: groupKey, in: context) {
                let goalsList = goals(for: group.id, in: context)
                let doneIds = Set(completions(dayKey: day, in: context).compactMap(\.goalId).filter { $0 != goal.id })
                let stillReady: Bool
                switch group.rewardModeValue {
                case .perTask:
                    stillReady = false
                case .allRequired:
                    let required = goalsList.filter { !$0.isOptional }
                    stillReady = !required.isEmpty && required.allSatisfy { doneIds.contains($0.id) }
                case .minimumCount:
                    let need = max(1, min(group.requiredCount, goalsList.count))
                    stillReady = doneIds.count >= need
                }
                if !stillReady {
                    if groupDone.minutesAwarded > 0 {
                        let result = PaymentService.shared.clawback(
                            amountMinutes: groupDone.minutesAwarded,
                            note: "Quest-Gruppe Rücknahme: \(group.title)",
                            in: context
                        )
                        clawed += result.amountMinutes
                    }
                    context.delete(groupDone)
                }
            }
        }

        try? context.save()
        TimepayNotifier.rescheduleAllQuestReminders(in: context)
        return QuestCompleteResult(
            success: true,
            message: clawed > 0 ? "Zurückgenommen (−\(clawed) Min)" : "Zurückgenommen",
            minutesAwarded: -clawed,
            groupJustCompleted: false
        )
    }

    private func tryAwardGroup(_ group: GoalGroup, day: String, in context: ModelContext) -> (minutes: Int, message: String) {
        let groupKey = GoalCompletion.groupKey(day: day, groupId: group.id)
        if completion(for: groupKey, in: context) != nil {
            return (0, "")
        }

        let goals = goals(for: group.id, in: context)
        let doneIds = Set(completions(dayKey: day, in: context).compactMap { $0.goalId })
        let required = goals.filter { !$0.isOptional }
        let doneRequired = required.filter { doneIds.contains($0.id) }
        let doneAny = goals.filter { doneIds.contains($0.id) }

        let ready: Bool
        switch group.rewardModeValue {
        case .perTask:
            return (0, "")
        case .allRequired:
            ready = !required.isEmpty && doneRequired.count == required.count
        case .minimumCount:
            let need = max(1, min(group.requiredCount, goals.count))
            ready = doneAny.count >= need
        }

        guard ready else { return (0, "") }
        let minutes = max(0, group.groupRewardMinutes)
        guard minutes > 0 else {
            insertCompletion(key: groupKey, day: day, groupId: group.id, goalId: nil, kind: .group, minutes: 0, ledgerId: nil, in: context)
            return (0, "")
        }

        let credit = PaymentService.shared.credit(
            amountMinutes: minutes,
            note: "Quest-Gruppe: \(group.title)",
            autoSplit: .quest,
            in: context
        )
        guard credit.success else { return (0, credit.message) }
        insertCompletion(
            key: groupKey,
            day: day,
            groupId: group.id,
            goalId: nil,
            kind: .group,
            minutes: minutes,
            ledgerId: credit.transactionId,
            in: context
        )
        return (minutes, credit.message)
    }

    func historyDays(in context: ModelContext, limit: Int = 30) -> [(dayKey: String, tasks: Int, groups: Int, minutes: Int)] {
        let all = (try? context.fetch(FetchDescriptor<GoalCompletion>(sortBy: [SortDescriptor(\.createdAt, order: .reverse)]))) ?? []
        var map: [String: (tasks: Int, groups: Int, minutes: Int)] = [:]
        for c in all {
            var row = map[c.dayKey] ?? (0, 0, 0)
            if c.kindValue == .task { row.tasks += 1 } else { row.groups += 1 }
            row.minutes += c.minutesAwarded
            map[c.dayKey] = row
        }
        return map.keys.sorted(by: >).prefix(limit).map { key in
            let row = map[key]!
            return (key, row.tasks, row.groups, row.minutes)
        }
    }

    // MARK: - Helpers

    private func completion(for key: String, in context: ModelContext) -> GoalCompletion? {
        let payoutKey = key
        let predicate = #Predicate<GoalCompletion> { $0.payoutKey == payoutKey }
        var descriptor = FetchDescriptor<GoalCompletion>(predicate: predicate)
        descriptor.fetchLimit = 1
        return try? context.fetch(descriptor).first
    }

    private func insertCompletion(
        key: String,
        day: String,
        groupId: UUID,
        goalId: UUID?,
        kind: GoalCompletionKind,
        minutes: Int,
        ledgerId: UUID?,
        in context: ModelContext
    ) {
        if completion(for: key, in: context) != nil { return }
        context.insert(GoalCompletion(
            payoutKey: key,
            dayKey: day,
            groupId: groupId,
            goalId: goalId,
            kind: kind,
            minutesAwarded: minutes,
            ledgerTxId: ledgerId
        ))
    }

    private func fetchGroup(_ id: UUID, in context: ModelContext) -> GoalGroup? {
        let all = (try? context.fetch(FetchDescriptor<GoalGroup>())) ?? []
        return all.first { $0.id == id }
    }

}
