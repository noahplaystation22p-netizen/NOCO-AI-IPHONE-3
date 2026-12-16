import Foundation
import SwiftData

@Model
final class GardenPlant {
    @Attribute(.unique) var id: UUID
    var speciesId: String
    var nickname: String
    /// 0…4 — see GardenStage
    var stageRaw: Int
    var growthPoints: Int
    /// 0…100
    var waterLevel: Int
    var lastWateredAt: Double
    var lastFertilizedAt: Double
    var lastGrowthTickAt: Double
    var potId: String
    var soilId: String
    var createdAt: Double
    var isFeatured: Bool
    /// 0…100 — builds after blooming toward a harvest.
    var fruitCharge: Int = 0
    var lastHarvestAt: Double = 0
    /// Care quality: watering thirsty plants + fertilizing.
    var careScore: Int = 0

    init(
        id: UUID = UUID(),
        speciesId: String,
        nickname: String = "",
        potId: String = "pot.clay",
        soilId: String = "soil.basic"
    ) {
        let now = Date().timeIntervalSince1970
        self.id = id
        self.speciesId = speciesId
        self.nickname = nickname
        self.stageRaw = GardenStage.seed.rawValue
        self.growthPoints = 0
        self.waterLevel = 70
        self.lastWateredAt = now
        self.lastFertilizedAt = 0
        self.lastGrowthTickAt = now
        self.potId = potId
        self.soilId = soilId
        self.createdAt = now
        self.isFeatured = false
        self.fruitCharge = 0
        self.lastHarvestAt = 0
        self.careScore = 0
    }

    var stage: GardenStage {
        get { GardenStage(rawValue: stageRaw) ?? .seed }
        set { stageRaw = newValue.rawValue }
    }

    var displayName: String {
        let nick = nickname.trimmingCharacters(in: .whitespacesAndNewlines)
        if !nick.isEmpty { return nick }
        return LifeGardenCatalog.species(speciesId)?.title ?? "Pflanze"
    }

    var species: GardenSpecies? {
        LifeGardenCatalog.species(speciesId)
    }

    var stageSymbol: String {
        species?.symbol(for: stageRaw) ?? "leaf.fill"
    }

    var needsWater: Bool { waterLevel < 35 }

    var canHarvest: Bool {
        stage == .blooming && fruitCharge >= 100
    }

    var ageDays: Int {
        max(0, Int((Date().timeIntervalSince1970 - createdAt) / 86_400.0))
    }
}

@Model
final class GardenInventoryItem {
    @Attribute(.unique) var id: UUID
    var itemId: String
    var quantity: Int

    init(id: UUID = UUID(), itemId: String, quantity: Int = 1) {
        self.id = id
        self.itemId = itemId
        self.quantity = max(0, quantity)
    }
}
