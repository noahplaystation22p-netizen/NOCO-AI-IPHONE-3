import SwiftUI

struct CardSkin: Identifiable, Equatable {
    let id: String
    let name: String
    let tagline: String
    let priceMinutes: Int
    let gradient: [Color]
    let accent: Color
    let metallic: Bool
    var featured: Bool = false
}

enum CardCatalog {
    static let all: [CardSkin] = [
        CardSkin(
            id: "classic",
            name: "Standard",
            tagline: "Deine erste TIMEPAY-Karte",
            priceMinutes: 0,
            gradient: [
                Color(red: 0.12, green: 0.22, blue: 0.42),
                Color(red: 0.04, green: 0.07, blue: 0.14),
                Color(red: 0.09, green: 0.14, blue: 0.26)
            ],
            accent: TimepayTheme.accentCyan,
            metallic: false
        ),
        CardSkin(
            id: "silver",
            name: "Silber",
            tagline: "Kühler Metallglanz",
            priceMinutes: 30,
            gradient: [
                Color(red: 0.72, green: 0.74, blue: 0.78),
                Color(red: 0.42, green: 0.45, blue: 0.50),
                Color(red: 0.22, green: 0.24, blue: 0.28)
            ],
            accent: Color.white,
            metallic: true
        ),
        CardSkin(
            id: "azure",
            name: "Azure",
            tagline: "Tiefes Ozeanblau",
            priceMinutes: 60,
            gradient: [
                Color(red: 0.10, green: 0.35, blue: 0.72),
                Color(red: 0.05, green: 0.14, blue: 0.38),
                Color(red: 0.02, green: 0.06, blue: 0.18)
            ],
            accent: TimepayTheme.accentBlueSoft,
            metallic: false
        ),
        CardSkin(
            id: "graphite",
            name: "Graphit",
            tagline: "Mattes Anthrazit",
            priceMinutes: 90,
            gradient: [
                Color(red: 0.28, green: 0.30, blue: 0.34),
                Color(red: 0.12, green: 0.13, blue: 0.15),
                Color(red: 0.06, green: 0.06, blue: 0.08)
            ],
            accent: Color(red: 0.75, green: 0.78, blue: 0.82),
            metallic: true
        ),
        CardSkin(
            id: "sapphire",
            name: "Saphir",
            tagline: "Nachtblau mit Cyan",
            priceMinutes: 120,
            gradient: [
                Color(red: 0.08, green: 0.18, blue: 0.55),
                Color(red: 0.04, green: 0.08, blue: 0.28),
                Color(red: 0.02, green: 0.20, blue: 0.40)
            ],
            accent: TimepayTheme.accentCyan,
            metallic: false
        ),
        CardSkin(
            id: "mist",
            name: "Nebel",
            tagline: "Weicher Nebelschleier",
            priceMinutes: 140,
            gradient: [
                Color(red: 0.72, green: 0.76, blue: 0.84),
                Color(red: 0.34, green: 0.40, blue: 0.52),
                Color(red: 0.16, green: 0.18, blue: 0.28)
            ],
            accent: Color(red: 0.86, green: 0.91, blue: 0.98),
            metallic: false
        ),
        CardSkin(
            id: "aurora",
            name: "Aurora",
            tagline: "Nordlicht-Reflex",
            priceMinutes: 160,
            gradient: [
                Color(red: 0.08, green: 0.32, blue: 0.42),
                Color(red: 0.10, green: 0.18, blue: 0.36),
                Color(red: 0.18, green: 0.42, blue: 0.38)
            ],
            accent: TimepayTheme.success,
            metallic: false
        ),
        CardSkin(
            id: "emerald",
            name: "Emerald",
            tagline: "Tieftes Blattgrün",
            priceMinutes: 170,
            gradient: [
                Color(red: 0.06, green: 0.32, blue: 0.22),
                Color(red: 0.04, green: 0.14, blue: 0.12),
                Color(red: 0.12, green: 0.48, blue: 0.32)
            ],
            accent: Color(red: 0.35, green: 0.92, blue: 0.55),
            metallic: false
        ),
        CardSkin(
            id: "crimson",
            name: "Crimson",
            tagline: "Warmes Rubinrot",
            priceMinutes: 175,
            gradient: [
                Color(red: 0.48, green: 0.08, blue: 0.14),
                Color(red: 0.18, green: 0.04, blue: 0.08),
                Color(red: 0.62, green: 0.16, blue: 0.22)
            ],
            accent: Color(red: 1.0, green: 0.42, blue: 0.48),
            metallic: true
        ),
        CardSkin(
            id: "nebula",
            name: "Nebula",
            tagline: "Violetter Weltraumglanz",
            priceMinutes: 185,
            gradient: [
                Color(red: 0.22, green: 0.10, blue: 0.42),
                Color(red: 0.08, green: 0.04, blue: 0.18),
                Color(red: 0.35, green: 0.18, blue: 0.55)
            ],
            accent: Color(red: 0.78, green: 0.55, blue: 1.0),
            metallic: false
        ),
        CardSkin(
            id: "pearl",
            name: "Pearl",
            tagline: "Sanfter Perlmutt-Schimmer",
            priceMinutes: 190,
            gradient: [
                Color(red: 0.92, green: 0.90, blue: 0.94),
                Color(red: 0.72, green: 0.74, blue: 0.82),
                Color(red: 0.55, green: 0.58, blue: 0.68)
            ],
            accent: Color(red: 0.35, green: 0.38, blue: 0.48),
            metallic: true
        ),
        CardSkin(
            id: "ember",
            name: "Ember",
            tagline: "Glut und warmes Licht",
            priceMinutes: 180,
            gradient: [
                Color(red: 0.72, green: 0.22, blue: 0.08),
                Color(red: 0.28, green: 0.06, blue: 0.04),
                Color(red: 0.95, green: 0.42, blue: 0.12)
            ],
            accent: Color(red: 1.0, green: 0.64, blue: 0.28),
            metallic: true
        ),
        CardSkin(
            id: "obsidian",
            name: "Obsidian",
            tagline: "Tiefschwarz Premium",
            priceMinutes: 200,
            gradient: [
                Color(red: 0.14, green: 0.14, blue: 0.16),
                Color(red: 0.04, green: 0.04, blue: 0.05),
                Color(red: 0.10, green: 0.12, blue: 0.18)
            ],
            accent: TimepayTheme.accentBlueSoft,
            metallic: true
        ),
        CardSkin(
            id: "platinum",
            name: "Platinum",
            tagline: "Helles Edelmetall",
            priceMinutes: 250,
            gradient: [
                Color(red: 0.88, green: 0.90, blue: 0.94),
                Color(red: 0.58, green: 0.62, blue: 0.70),
                Color(red: 0.32, green: 0.36, blue: 0.44)
            ],
            accent: Color(red: 0.15, green: 0.18, blue: 0.28),
            metallic: true
        ),
        CardSkin(
            id: "imperial",
            name: "Imperial",
            tagline: "Königsblau & Gold",
            priceMinutes: 320,
            gradient: [
                Color(red: 0.18, green: 0.14, blue: 0.42),
                Color(red: 0.08, green: 0.06, blue: 0.22),
                Color(red: 0.28, green: 0.20, blue: 0.10)
            ],
            accent: Color(red: 0.92, green: 0.78, blue: 0.35),
            metallic: true
        ),
        CardSkin(
            id: "legend",
            name: "Legend",
            tagline: "Ultimative TIMEPAY-Karte",
            priceMinutes: 400,
            gradient: [
                Color(red: 0.05, green: 0.08, blue: 0.16),
                Color(red: 0.12, green: 0.28, blue: 0.55),
                Color(red: 0.05, green: 0.45, blue: 0.55)
            ],
            accent: TimepayTheme.accentCyan,
            metallic: true
        ),
        CardSkin(
            id: "chronos",
            name: "Chronos",
            tagline: "Die Karte, die Zeit sichtbar macht — Signature Edition",
            priceMinutes: 550,
            gradient: [
                Color(red: 0.02, green: 0.04, blue: 0.10),
                Color(red: 0.08, green: 0.42, blue: 0.72),
                Color(red: 0.55, green: 0.88, blue: 1.0),
                Color(red: 0.04, green: 0.12, blue: 0.28)
            ],
            accent: Color(red: 0.55, green: 0.95, blue: 1.0),
            metallic: true,
            featured: true
        )
    ]

    /// Winter is an atmosphere, not a selectable skin.
    static let winterThemePriceMinutes = 5

    static func skin(id: String) -> CardSkin {
        // Legacy: older installs may still have `winter` selected — map to Standard.
        if id == "winter" { return all[0] }
        return all.first(where: { $0.id == id }) ?? all[0]
    }
}
