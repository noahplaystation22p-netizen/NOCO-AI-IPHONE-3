import Foundation
import SwiftData

/// Chill Life Garden mini-game — minutes shop, growth without death, slow harvest.
@MainActor
enum LifeGardenService {
    static let maxPlants = 5
    static let waterReminderThreshold = 35
    static let careBonusMinutes = 1
    static let harvestRewardMinutes = 1
    static let waterPerCharge = 40
    static let fertilizerBoostPoints = 12
    static let autoWaterItemCost = 5
    private static let growthTickHours: Double = 4
    private static let waterDecayPerTick = 8
    private static let baseGrowthPerTick = 6
    private static let autoWaterKey = "timepay.lifegarden.autoWater"

    static var autoWaterEnabled: Bool {
        get { UserDefaults.standard.bool(forKey: autoWaterKey) }
        set { UserDefaults.standard.set(newValue, forKey: autoWaterKey) }
    }

    // MARK: - Queries

    static func allPlants(in context: ModelContext) -> [GardenPlant] {
        (try? context.fetch(FetchDescriptor<GardenPlant>(sortBy: [SortDescriptor(\.createdAt)]))) ?? []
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
            return (false, "Nicht genug Minuten (\(item.priceMinutes))")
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

    @discardableResult
    static func plantSeed(speciesId: String, nickname: String = "", in context: ModelContext) -> (ok: Bool, message: String) {
        guard allPlants(in: context).count < maxPlants else {
            return (false, "Maximal \(maxPlants) Pflanzen")
        }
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
            return (false, "Kein Wasser — im Shop oder Auto-Gießen")
        }
        guard consume("water.charge", amount: 1, in: context) else {
            return (false, "Wasser konnte nicht verbraucht werden")
        }
        let thirsty = plant.needsWater
        plant.waterLevel = min(100, plant.waterLevel + waterPerCharge)
        plant.lastWateredAt = Date().timeIntervalSince1970
        if thirsty {
            plant.careScore = min(200, plant.careScore + 2)
        }
        try? context.save()

        var msg = "Gegossen · \(plant.waterLevel)% Wasser"
        if thirsty, grantCareBonusIfEligible(in: context) {
            msg += " · +\(careBonusMinutes) Min"
        }
        TimepayNotifier.rescheduleLifeGardenReminders(in: context)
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
        plant.careScore = min(200, plant.careScore + 4)
        let speed = plant.species?.growthSpeed ?? 1.0
        let boost = Int((Double(fertilizerBoostPoints) * speed).rounded())
        applyGrowth(plant, points: boost)
        try? context.save()
        return (true, "Gedüngt · +\(boost) Wachstum")
    }

    /// Harvest ripe fruits: +1 Min, +1 seed, fruits reset while plant stays blooming.
    @discardableResult
    static func harvest(_ plant: GardenPlant, in context: ModelContext) -> (ok: Bool, message: String) {
        guard plant.canHarvest else {
            if plant.stage != .blooming {
                return (false, "Noch zu klein — erst wachsen lassen")
            }
            return (false, "Früchte noch nicht reif (\(plant.fruitCharge)%)")
        }
        let credited = PaymentService.shared.credit(
            amountMinutes: harvestRewardMinutes,
            note: "Life Garden Ernte",
            in: context
        )
        guard credited.success else {
            return (false, credited.message)
        }
        if let seed = LifeGardenCatalog.seedItem(forSpecies: plant.speciesId) {
            addInventory(itemId: seed.id, amount: 1, in: context)
        }
        plant.fruitCharge = 0
        plant.lastHarvestAt = Date().timeIntervalSince1970
        // Soft reset toward next fruit cycle — plant stays grown.
        plant.growthPoints = max(GardenStage.blooming.threshold, plant.growthPoints - 25)
        try? context.save()
        TimepayNotifier.rescheduleLifeGardenReminders(in: context)
        return (true, "Ernte! +\(harvestRewardMinutes) Min · +1 Samen")
    }

    // MARK: - Auto water

    /// Buys a water charge from balance if needed and waters thirsty plants. Called after salary / on tick.
    @discardableResult
    static func runAutoWaterIfNeeded(in context: ModelContext) -> Int {
        guard autoWaterEnabled else { return 0 }
        let thirsty = allPlants(in: context).filter(\.needsWater)
        guard !thirsty.isEmpty else { return 0 }
        var watered = 0
        for plant in thirsty {
            if inventoryQuantity("water.charge", in: context) < 1 {
                let bal = PaymentService.shared.balance(in: context)
                guard bal >= autoWaterItemCost else { break }
                let bought = buy(itemId: "water.charge", in: context)
                guard bought.ok else { break }
            }
            let r = water(plant, in: context)
            if r.ok { watered += 1 }
        }
        return watered
    }

    // MARK: - Growth tick

    /// Decay water, award growth when hydrated. Never kills plant. Builds fruit after blooming.
    static func tickGrowth(in context: ModelContext) {
        let plants = allPlants(in: context)
        guard !plants.isEmpty else { return }
        let now = Date().timeIntervalSince1970
        for plant in plants {
            let last = plant.lastGrowthTickAt > 0 ? plant.lastGrowthTickAt : plant.createdAt
            let elapsedHours = max(0, (now - last) / 3600.0)
            guard elapsedHours >= 0.5 else { continue }

            let ticks = min(12, Int(elapsedHours / growthTickHours) + (elapsedHours >= growthTickHours ? 0 : 1))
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
                    buildFruit(plant, now: now)
                }
            }
            plant.lastGrowthTickAt = now
        }
        _ = runAutoWaterIfNeeded(in: context)
        try? context.save()
        TimepayNotifier.rescheduleLifeGardenReminders(in: context)
    }

    static func statusLine(for plant: GardenPlant) -> String {
        if plant.canHarvest {
            return "Ernte bereit"
        }
        if plant.needsWater {
            return "\(plant.stage.title) · braucht Wasser"
        }
        if plant.stage == .blooming, plant.fruitCharge > 0 {
            return "Früchte \(plant.fruitCharge)%"
        }
        return "\(plant.stage.title) · \(plant.waterLevel)% Wasser"
    }

    // MARK: - Private

    private static func buildFruit(_ plant: GardenPlant, now: Double) {
        guard plant.stage == .blooming else { return }
        // Cooldown after harvest (~2–3 days soft gate via fruitCharge only).
        if plant.lastHarvestAt > 0, now - plant.lastHarvestAt < 36 * 3600 { return }
        // Young blooming plants need a bit of age before first fruit (~care-dependent).
        let minAgeDays = max(18, Int(28.0 / (plant.species?.growthSpeed ?? 1.0)))
        if plant.lastHarvestAt == 0, plant.ageDays < minAgeDays { return }

        var gain = 3.0
        if plant.careScore > 40 { gain += 1.5 }
        if plant.careScore > 80 { gain += 1.5 }
        if plant.lastFertilizedAt > 0, now - plant.lastFertilizedAt < 48 * 3600 {
            gain += 2
        }
        if plant.waterLevel < 50 { gain *= 0.4 }
        plant.fruitCharge = min(100, plant.fruitCharge + max(1, Int(gain.rounded())))
    }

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
        return true
    }
}
