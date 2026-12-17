import Foundation
import SwiftData

struct WeeklyReviewStats: Equatable {
    var spentMinutes: Int
    var questMinutes: Int
    var streakDays: Int
    var weekLabel: String
}

/// Lightweight rollup for the home “Diese Woche” card.
@MainActor
enum WeeklyReviewService {
    static func stats(in context: ModelContext, now: Date = Date()) -> WeeklyReviewStats {
        let cal = Calendar.current
        let weekStart = cal.date(from: cal.dateComponents([.yearForWeekOfYear, .weekOfYear], from: now))
            ?? cal.startOfDay(for: now)
        let start = weekStart
        let predicate = #Predicate<LedgerTransaction> { $0.createdAt >= start }
        let txs = (try? context.fetch(FetchDescriptor<LedgerTransaction>(predicate: predicate))) ?? []
        var spent = 0
        var quest = 0
        for tx in txs {
            let note = (tx.note ?? "").lowercased()
            if tx.kindValue == .debit {
                spent += max(0, tx.amountMinutes)
            } else if tx.kindValue == .credit, note.hasPrefix("quest") {
                quest += max(0, tx.amountMinutes)
            }
        }
        let streak = PaymentService.shared.settings(in: context).streakCount
        let y = cal.component(.yearForWeekOfYear, from: now)
        let w = cal.component(.weekOfYear, from: now)
        return WeeklyReviewStats(
            spentMinutes: spent,
            questMinutes: quest,
            streakDays: streak,
            weekLabel: String(format: "KW %02d · %d", w, y)
        )
    }

    static func summaryLine(_ s: WeeklyReviewStats) -> String {
        "−\(s.spentMinutes) Min · +\(s.questMinutes) Quest · \(s.streakDays) Streak"
    }
}
