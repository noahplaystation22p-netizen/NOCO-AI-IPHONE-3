import Foundation
import SwiftData

enum LuckWheelPrize: String, CaseIterable, Identifiable {
    case min20
    case min10
    case min5
    case seedMint
    case seedSun
    case seedFern
    case soil
    case water
    case fertilizer
    case pot
    case themeGraphite
    case themeAzure
    case themeSapphire
    case themeWinter
    case themeAurora
    case themeEmerald
    case themeCrimson
    case themeNebula
    case themePearl

    var id: String { rawValue }

    var title: String {
        switch self {
        case .min20: return "20 Min"
        case .min10: return "10 Min"
        case .min5: return "5 Min"
        case .seedMint: return "Samen Minze"
        case .seedSun: return "Samen Sonne"
        case .seedFern: return "Samen Farn"
        case .soil: return "Erde"
        case .water: return "Wasser"
        case .fertilizer: return "Dünger"
        case .pot: return "Topf"
        case .themeGraphite: return "Graphit"
        case .themeAzure: return "Azure"
        case .themeSapphire: return "Saphir"
        case .themeWinter: return "Winter"
        case .themeAurora: return "Aurora"
        case .themeEmerald: return "Emerald"
        case .themeCrimson: return "Crimson"
        case .themeNebula: return "Nebula"
        case .themePearl: return "Pearl"
        }
    }

    var symbol: String {
        switch self {
        case .min20, .min10, .min5: return "clock.fill"
        case .seedMint, .seedSun, .seedFern: return "leaf.circle.fill"
        case .soil: return "mountain.2.fill"
        case .water: return "drop.fill"
        case .fertilizer: return "sparkles"
        case .pot: return "cup.and.saucer.fill"
        case .themeWinter: return "snowflake"
        default: return "creditcard.fill"
        }
    }

    /// Relative weight for the daily guaranteed spin (no empty / loss wedges).
    var weight: Double {
        switch self {
        case .min5: return 18
        case .min10: return 12
        case .min20: return 6
        case .water: return 14
        case .soil: return 10
        case .fertilizer: return 8
        case .seedMint, .seedSun, .seedFern: return 7
        case .pot: return 6
        case .themeGraphite, .themeAzure, .themeSapphire, .themeWinter,
             .themeAurora, .themeEmerald, .themeCrimson, .themeNebula, .themePearl:
            return 3.5
        }
    }
}

@MainActor
enum LuckWheelService {
    private static let lastSpinKey = "timepay.luckwheel.lastSpinAt"
    private static let cooldown: TimeInterval = 24 * 3600

    static var lastSpinAt: Date? {
        let t = UserDefaults.standard.double(forKey: lastSpinKey)
        return t > 0 ? Date(timeIntervalSince1970: t) : nil
    }

    static var nextSpinAt: Date? {
        guard let last = lastSpinAt else { return nil }
        return last.addingTimeInterval(cooldown)
    }

    static var canSpin: Bool {
        guard let next = nextSpinAt else { return true }
        return Date() >= next
    }

    static var cooldownRemaining: TimeInterval {
        guard let next = nextSpinAt else { return 0 }
        return max(0, next.timeIntervalSinceNow)
    }

    static func pickPrize() -> LuckWheelPrize {
        let total = LuckWheelPrize.allCases.reduce(0.0) { $0 + $1.weight }
        var r = Double.random(in: 0..<total)
        for prize in LuckWheelPrize.allCases {
            r -= prize.weight
            if r < 0 { return prize }
        }
        return .min5
    }

    @discardableResult
    static func grant(_ prize: LuckWheelPrize, in context: ModelContext) -> (ok: Bool, message: String) {
        switch prize {
        case .min20:
            return creditMinutes(20, note: "Glücksrad 20 Min", in: context)
        case .min10:
            return creditMinutes(10, note: "Glücksrad 10 Min", in: context)
        case .min5:
            return creditMinutes(5, note: "Glücksrad 5 Min", in: context)
        case .seedMint:
            return grantGarden("seed.mint", title: "Samen · Zeitminze", in: context)
        case .seedSun:
            return grantGarden("seed.sunflower", title: "Samen · Sonnenfokus", in: context)
        case .seedFern:
            return grantGarden("seed.fern", title: "Samen · Fokusfarn", in: context)
        case .soil:
            return grantGarden("soil.basic", title: "Erde", in: context)
        case .water:
            return grantGarden("water.charge", title: "Gießkanne Wasser", in: context)
        case .fertilizer:
            return grantGarden("fertilizer.basic", title: "Dünger", in: context)
        case .pot:
            return grantGarden("pot.clay", title: "Blumentopf", in: context)
        case .themeGraphite:
            return grantTheme("graphite", in: context)
        case .themeAzure:
            return grantTheme("azure", in: context)
        case .themeSapphire:
            return grantTheme("sapphire", in: context)
        case .themeWinter:
            return grantWinter(in: context)
        case .themeAurora:
            return grantTheme("aurora", in: context)
        case .themeEmerald:
            return grantTheme("emerald", in: context)
        case .themeCrimson:
            return grantTheme("crimson", in: context)
        case .themeNebula:
            return grantTheme("nebula", in: context)
        case .themePearl:
            return grantTheme("pearl", in: context)
        }
    }

    static func markSpun(now: Date = Date()) {
        UserDefaults.standard.set(now.timeIntervalSince1970, forKey: lastSpinKey)
    }

    private static func creditMinutes(_ amount: Int, note: String, in context: ModelContext) -> (Bool, String) {
        let r = PaymentService.shared.credit(amountMinutes: amount, note: note, in: context)
        return (r.success, r.success ? "+\(amount) Min" : r.message)
    }

    private static func grantGarden(_ itemId: String, title: String, in context: ModelContext) -> (Bool, String) {
        let rows = (try? context.fetch(FetchDescriptor<GardenInventoryItem>())) ?? []
        if let existing = rows.first(where: { $0.itemId == itemId }) {
            existing.quantity += 1
        } else {
            context.insert(GardenInventoryItem(itemId: itemId, quantity: 1))
        }
        try? context.save()
        return (true, "+\(title)")
    }

    private static func grantTheme(_ id: String, in context: ModelContext) -> (Bool, String) {
        guard let wallet = (try? context.fetch(FetchDescriptor<WalletState>()))?.first else {
            return (false, "Kein Konto")
        }
        var owned = wallet.ownedCardIdSet
        let skin = CardCatalog.skin(id: id)
        if owned.contains(id) {
            return (true, "\(skin.name) hast du schon — bleibt freigeschaltet")
        }
        owned.insert(id)
        wallet.ownedCardIds = owned.sorted().joined(separator: ",")
        try? context.save()
        return (true, "Theme \(skin.name) freigeschaltet")
    }

    private static func grantWinter(in context: ModelContext) -> (Bool, String) {
        let s = PaymentService.shared.settings(in: context)
        if s.winterThemeOwned {
            return (true, "Winter-Theme hast du schon")
        }
        s.winterThemeOwned = true
        try? context.save()
        return (true, "Winter-Theme freigeschaltet")
    }
}
