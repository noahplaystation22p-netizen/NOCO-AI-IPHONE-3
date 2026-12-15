import Foundation
import SwiftData

enum SharedModelContainer {
    static let shared: ModelContainer = {
        do {
            return try make()
        } catch {
            fatalError("SwiftData container failed: \(error)")
        }
    }()

    static func make() throws -> ModelContainer {
        let schema = Schema([
            WalletState.self,
            LedgerTransaction.self,
            ActivityDefinition.self,
            NFCTagBinding.self,
            AppSettings.self,
            GoalGroup.self,
            DailyGoal.self,
            GoalCompletion.self,
            RuleChangeLog.self,
            LimitChangeLog.self,
            FreezeSchedule.self,
            CoolingRule.self,
            PendingCoolingPayment.self,
            PreBooking.self,
            Zeitvertrag.self,
            GardenPlant.self,
            GardenInventoryItem.self
        ])
        let configuration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: false)
        return try ModelContainer(for: schema, configurations: [configuration])
    }
}
