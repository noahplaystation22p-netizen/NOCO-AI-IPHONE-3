import Foundation
import SwiftData

/// Quests marked „Unbedingt zu erledigen“ block all payouts until done today.
@MainActor
enum QuestPaymentGate {
    /// Enabled, active-group payment-gate quests not yet completed today.
    static func pendingMustDo(in context: ModelContext) -> [DailyGoal] {
        let engine = QuestRewardEngine.shared
        let day = QuestDay.key(in: context)
        let groups = engine.activeGroups(in: context)
        let activeIds = Set(groups.map(\.id))
        let all = (try? context.fetch(FetchDescriptor<DailyGoal>())) ?? []
        return all.filter { goal in
            guard goal.isEnabled, goal.isPaymentGate, activeIds.contains(goal.groupId) else { return false }
            return !engine.isGoalDone(goal.id, dayKey: day, in: context)
        }
        .sorted { $0.sortOrder < $1.sortOrder }
    }

    static func titles(in context: ModelContext) -> [String] {
        pendingMustDo(in: context).map(\.title)
    }

    static func isBlocked(in context: ModelContext) -> Bool {
        !pendingMustDo(in: context).isEmpty
    }

    static func blockMessage(in context: ModelContext) -> String {
        let names = titles(in: context)
        guard !names.isEmpty else { return "" }
        if names.count == 1 {
            return "Zuerst Quest „\(names[0])“ erledigen"
        }
        return "Zuerst \(names.count) Pflicht-Quests erledigen: \(names.prefix(3).joined(separator: ", "))"
    }

    /// Open required (non-optional) quests today — for Home/Pay chips.
    static func pendingRequired(in context: ModelContext) -> [DailyGoal] {
        let engine = QuestRewardEngine.shared
        let day = QuestDay.key(in: context)
        let groups = engine.activeGroups(in: context)
        let activeIds = Set(groups.map(\.id))
        let all = (try? context.fetch(FetchDescriptor<DailyGoal>())) ?? []
        return all.filter { goal in
            guard goal.isEnabled, !goal.isOptional, activeIds.contains(goal.groupId) else { return false }
            return !engine.isGoalDone(goal.id, dayKey: day, in: context)
        }
        .sorted { $0.sortOrder < $1.sortOrder }
    }

    static var openQuestChipCount: (mustDo: Int, required: Int, total: Int) {
        // Convenience for UI — call with context via openQuestSummary.
        (0, 0, 0)
    }

    static func openQuestSummary(in context: ModelContext) -> (mustDo: Int, required: Int, total: Int) {
        let must = pendingMustDo(in: context).count
        let req = pendingRequired(in: context).count
        return (must, req, max(must, req))
    }
}
