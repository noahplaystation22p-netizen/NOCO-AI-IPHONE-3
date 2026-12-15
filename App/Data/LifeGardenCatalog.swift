import Foundation

enum GardenItemKind: String, Codable {
    case seed
    case soil
    case water
    case fertilizer
    case pot
}

struct GardenCatalogItem: Identifiable, Equatable {
    var id: String
    var kind: GardenItemKind
    var title: String
    var subtitle: String
    var priceMinutes: Int
    /// For seeds: species id.
    var speciesId: String?
    var seasonTag: String?
    var systemImage: String
}

struct GardenSpecies: Identifiable, Equatable {
    var id: String
    var title: String
    var blurb: String
    /// Growth points multiplier (1.0 = normal).
    var growthSpeed: Double
    var seasonTag: String?
    /// SF Symbols per stage 0…4.
    var stageSymbols: [String]

    func symbol(for stage: Int) -> String {
        let idx = min(stageSymbols.count - 1, max(0, stage))
        return stageSymbols[idx]
    }
}

enum GardenStage: Int, CaseIterable, Comparable {
    case seed = 0
    case seedling = 1
    case small = 2
    case mature = 3
    case blooming = 4

    static func < (lhs: GardenStage, rhs: GardenStage) -> Bool {
        lhs.rawValue < rhs.rawValue
    }

    var title: String {
        switch self {
        case .seed: return "Samen"
        case .seedling: return "Keimling"
        case .small: return "Kleine Pflanze"
        case .mature: return "Ausgewachsen"
        case .blooming: return "Blühend"
        }
    }

    /// Cumulative growth points needed to reach this stage.
    var threshold: Int {
        switch self {
        case .seed: return 0
        case .seedling: return 20
        case .small: return 50
        case .mature: return 90
        case .blooming: return 140
        }
    }

    static func from(growthPoints: Int) -> GardenStage {
        let pts = max(0, growthPoints)
        if pts >= GardenStage.blooming.threshold { return .blooming }
        if pts >= GardenStage.mature.threshold { return .mature }
        if pts >= GardenStage.small.threshold { return .small }
        if pts >= GardenStage.seedling.threshold { return .seedling }
        return .seed
    }
}

enum LifeGardenCatalog {
    static let species: [GardenSpecies] = [
        GardenSpecies(
            id: "mint",
            title: "Zeitminze",
            blurb: "Ruhig und pflegeleicht — wächst gleichmäßig.",
            growthSpeed: 1.0,
            seasonTag: nil,
            stageSymbols: ["circle.fill", "leaf", "leaf.fill", "tree", "camera.macro"]
        ),
        GardenSpecies(
            id: "sunflower",
            title: "Sonnenfokus",
            blurb: "Schneller, aber durstiger.",
            growthSpeed: 1.25,
            seasonTag: nil,
            stageSymbols: ["circle.fill", "leaf", "leaf.fill", "tree.fill", "sun.max.fill"]
        ),
        GardenSpecies(
            id: "fern",
            title: "Fokusfarn",
            blurb: "Langsam, robust, wenig Drama.",
            growthSpeed: 0.85,
            seasonTag: nil,
            stageSymbols: ["circle.fill", "leaf", "leaf.fill", "tree", "fan.fill"]
        )
    ]

    static let items: [GardenCatalogItem] = [
        GardenCatalogItem(
            id: "seed.mint",
            kind: .seed,
            title: "Samen · Zeitminze",
            subtitle: "Starte eine neue Pflanze",
            priceMinutes: 20,
            speciesId: "mint",
            systemImage: "drop.circle"
        ),
        GardenCatalogItem(
            id: "seed.sunflower",
            kind: .seed,
            title: "Samen · Sonnenfokus",
            subtitle: "Wächst etwas schneller",
            priceMinutes: 20,
            speciesId: "sunflower",
            systemImage: "sun.max"
        ),
        GardenCatalogItem(
            id: "seed.fern",
            kind: .seed,
            title: "Samen · Fokusfarn",
            subtitle: "Langsam & entspannt",
            priceMinutes: 20,
            speciesId: "fern",
            systemImage: "leaf.circle"
        ),
        GardenCatalogItem(
            id: "soil.basic",
            kind: .soil,
            title: "Erde",
            subtitle: "Braucht jede neue Pflanzung",
            priceMinutes: 10,
            systemImage: "mountain.2.fill"
        ),
        GardenCatalogItem(
            id: "water.charge",
            kind: .water,
            title: "Gießkanne Wasser",
            subtitle: "Eine Ladung zum Gießen",
            priceMinutes: 5,
            systemImage: "drop.fill"
        ),
        GardenCatalogItem(
            id: "fertilizer.basic",
            kind: .fertilizer,
            title: "Dünger",
            subtitle: "Schub fürs Wachstum",
            priceMinutes: 15,
            systemImage: "sparkles"
        ),
        GardenCatalogItem(
            id: "pot.clay",
            kind: .pot,
            title: "Blumentopf",
            subtitle: "Für eine neue Pflanze",
            priceMinutes: 25,
            systemImage: "cup.and.saucer.fill"
        )
    ]

    static func item(_ id: String) -> GardenCatalogItem? {
        items.first { $0.id == id }
    }

    static func species(_ id: String) -> GardenSpecies? {
        species.first { $0.id == id }
    }

    static func seedItem(forSpecies speciesId: String) -> GardenCatalogItem? {
        items.first { $0.kind == .seed && $0.speciesId == speciesId }
    }
}
