import Foundation
import SwiftData

/// Chill Life Garden mini-game — minutes shop, growth without death.
@MainActor
enum LifeGardenService {
    static let waterReminderThreshold = 35
    static let careBonusMinutes = 1
    static let waterPerCharge = 40
    static let fertilizerBoostPoints = 12
    /// Hours between growth ticks that still apply when hydrated.
    private static let growthTickHours: Double = 4
    private static let waterDecayPerTick = 8
    private static let baseGrowthPerTick = 6

    // MARK: - Queries

    static func allPlants(in context: ModelContext) -> [GardenPlant] {
        let all = (try? context.fetch(FetchDescriptor<GardenPlant>(sortBy: [SortDescriptor(\.createdAt)]))) ?? []
        return all
    }

    static func featuredPlant(in context: ModelContext) -> GardenPlant? {
        let plants = allPlants(in: context)
        return plants.first(where: \.isFeatured) ?? plants.last
    }

    static func inventoryQuantity(_ itemId: String, in context: ModelContext) -> Int {
        inventoryItem(itemId, in: context)?.quantity ?? 0
    }

    static func inventoryRows(in context: ModelContext) -> [GardenInventoryItem] {
        ((try? context.fetch(FetchDescriptor<GardenInventoryItem>())) ?? [])
            .filter { $0.quantity > 0 }
            .sorted { $0.itemId < $1.itemId }
    }

    // MARK: - Shop

    @discardableResult
    static func buy(itemId: String, in context: ModelContext) -> (ok: Bool, message: String) {
        guard let item = LifeGardenCatalog.item(itemId) else {
            return (false, "Unbekannter Artikel")
        }
        let bal = PaymentService.shared.balance(in: context)
        guard bal >= item.priceMinutes else {
            return (false, "Nicht genügend Guthaben (\(item.priceMinutes) Min)")
        }
        let result = PaymentService.shared.clawback(
            amountMinutes: item.priceMinutes,
            note: "Life Garden \(item.title)",
            in: context
        )
        guard result.success, result.amountMinutes >= item.priceMinutes else {
            return (false, result.message)
        }
        addInventory(itemId: item.id, amount: 1, in: context)
        try? context.save()
        return (true, "+\(item.title) (−\(item.priceMinutes) Min)")
    }

    // MARK: - Planting

    /// Needs 1 seed (species), 1 soil, 1 pot in inventory.
    @discardableResult
    static func plantSeed(speciesId: String, nickname: String = "", in context: ModelContext) -> (ok: Bool, message: String) {
        guard LifeGardenCatalog.species(speciesId) != nil else {
            return (false, "Unbekannte Art")
        }
        guard let seed = LifeGardenCatalog.seedItem(forSpecies: speciesId) else {
            return (false, "Kein Samen für diese Art")
        }
        let soilId = "soil.basic"
        let potId = "pot.clay"
        guard inventoryQuantity(seed.id, in: context) >= 1 else {
            return (false, "Samen fehlt — im Shop kaufen")
        }
        guard inventoryQuantity(soilId, in: context) >= 1 else {
            return (false, "Erde fehlt — im Shop kaufen")
        }
        guard inventoryQuantity(potId, in: context) >= 1 else {
            return (false, "Topf fehlt — im Shop kaufen")
        }
        guard consume(seed.id, amount: 1, in: context),
              consume(soilId, amount: 1, in: context),
              consume(potId, amount: 1, in: context) else {
            return (false, "Inventar konnte nicht abgebucht werden")
        }

        let plant = GardenPlant(
            speciesId: speciesId,
            nickname: nickname,
            potId: potId,
            soilId: soilId
        )
        if allPlants(in: context).isEmpty {
            plant.isFeatured = true
        }
        context.insert(plant)
        try? context.save()
        return (true, "\(plant.displayName) gepflanzt")
    }

    @discardableResult
    static func setFeatured(_ plant: GardenPlant, in context: ModelContext) -> (ok: Bool, message: String) {
        for p in allPlants(in: context) {
            p.isFeatured = (p.id == plant.id)
        }
        try? context.save()
        return (true, "\(plant.displayName) ist jetzt auf dem Home")
    }

    // MARK: - Care

    @discardableResult
    static func water(_ plant: GardenPlant, in context: ModelContext) -> (ok: Bool, message: String) {
        guard inventoryQuantity("water.charge", in: context) >= 1 else {
            return (false, "Kein Wasser — im Shop nachfüllen")
        }
        guard consume("water.charge", amount: 1, in: context) else {
            return (false, "Wasser konnte nicht verbraucht werden")
        }
        let thirsty = plant.needsWater
        plant.waterLevel = min(100, plant.waterLevel + waterPerCharge)
        plant.lastWateredAt = Date().timeIntervalSince1970
        try? context.save()

        var msg = "Gegossen · Wasser \(plant.waterLevel)%"
        if thirsty, grantCareBonusIfEligible(in: context) {
            msg += " · +\(careBonusMinutes) Min Pflege"
        }
        TimepayNotifier.rescheduleLifeGardenWaterReminder(in: context)
        return (true, msg)
    }

    @discardableResult
    static func fertilize(_ plant: GardenPlant, in context: ModelContext) -> (ok: Bool, message: String) {
        guard inventoryQuantity("fertilizer.basic", in: context) >= 1 else {
            return (false, "Kein Dünger — im Shop kaufen")
        }
        let now = Date().timeIntervalSince1970
        if plant.lastFertilizedAt > 0, now - plant.lastFertilizedAt < 12 * 3600 {
            return (false, "Dünger erst wieder in ein paar Stunden")
        }
        guard consume("fertilizer.basic", amount: 1, in: context) else {
            return (false, "Dünger konnte nicht verbraucht werden")
        }
        plant.lastFertilizedAt = now
        let speed = plant.species?.growthSpeed ?? 1.0
        let boost = Int((Double(fertilizerBoostPoints) * speed).rounded())
        applyGrowth(plant, points: boost)
        try? context.save()
        return (true, "Gedüngt · +\(boost) Wachstum")
    }

    // MARK: - Growth tick

    /// Decay water, award growth when hydrated. Never regresses stage / kills plant.
    static func tickGrowth(in context: ModelContext) {
        let plants = allPlants(in: context)
        guard !plants.isEmpty else { return }
        let now = Date().timeIntervalSince1970
        for plant in plants {
            let last = plant.lastGrowthTickAt > 0 ? plant.lastGrowthTickAt : plant.createdAt
            let elapsedHours = max(0, (now - last) / 3600.0)
            guard elapsedHours >= 0.5 else { continue }

            let ticks = min(12, Int(elapsedHours / growthTickHours) + (elapsedHours >= growthTickHours ? 0 : 1))
            // At least one soft tick if ≥30 min since last
            let steps = max(1, min(8, ticks == 0 ? 1 : ticks))

            for _ in 0..<steps {
                plant.waterLevel = max(0, plant.waterLevel - waterDecayPerTick)
                if plant.waterLevel >= 25 {
                    let speed = plant.species?.growthSpeed ?? 1.0
                    var points = Double(baseGrowthPerTick) * speed
                    if plant.lastFertilizedAt > 0, now - plant.lastFertilizedAt < 24 * 3600 {
                        points *= 1.35
                    }
                    if plant.waterLevel < 50 {
                        points *= 0.45
                    }
                    applyGrowth(plant, points: max(1, Int(points.rounded())))
                }
                // Low water: no growth, no death
            }
            plant.lastGrowthTickAt = now
        }
        try? context.save()
        TimepayNotifier.rescheduleLifeGardenWaterReminder(in: context)
    }

    static func statusLine(for plant: GardenPlant) -> String {
        if plant.needsWater {
            return "\(plant.stage.title) · braucht Wasser"
        }
        return "\(plant.stage.title) · \(plant.waterLevel)% Wasser"
    }

    // MARK: - Private

    private static func applyGrowth(_ plant: GardenPlant, points: Int) {
        guard points > 0 else { return }
        plant.growthPoints = min(500, plant.growthPoints + points)
        let next = GardenStage.from(growthPoints: plant.growthPoints)
        if next > plant.stage {
            plant.stage = next
        } else {
            plant.stageRaw = next.rawValue
        }
    }

    private static func inventoryItem(_ itemId: String, in context: ModelContext) -> GardenInventoryItem? {
        let all = (try? context.fetch(FetchDescriptor<GardenInventoryItem>())) ?? []
        return all.first { $0.itemId == itemId }
    }

    private static func addInventory(itemId: String, amount: Int, in context: ModelContext) {
        if let existing = inventoryItem(itemId, in: context) {
            existing.quantity += amount
        } else {
            context.insert(GardenInventoryItem(itemId: itemId, quantity: amount))
        }
    }

    @discardableResult
    private static func consume(_ itemId: String, amount: Int, in context: ModelContext) -> Bool {
        guard let row = inventoryItem(itemId, in: context), row.quantity >= amount else { return false }
        row.quantity -= amount
        if row.quantity <= 0 {
            context.delete(row)
        }
        return true
    }

    private static func grantCareBonusIfEligible(in context: ModelContext) -> Bool {
        let settings = PaymentService.shared.settings(in: context)
        let day = QuestDay.key(in: context)
        let key = "timepay.lifegarden.careBonusDay"
        if UserDefaults.standard.string(forKey: key) == day { return false }
        let credited = PaymentService.shared.credit(
            amountMinutes: careBonusMinutes,
            note: "Life Garden Pflegebonus",
            in: context
        )
        guard credited.success else { return false }
        UserDefaults.standard.set(day, forKey: key)
        _ = settings
        return true
    }
}
