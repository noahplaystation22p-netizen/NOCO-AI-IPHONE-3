import Foundation
import SwiftUI

/// Modular home blocks the user can show, hide, and reorder.
enum HomeWidgetKind: String, CaseIterable, Identifiable, Codable, Hashable {
    case card
    case pay
    case ledger
    case today
    case session
    case credit
    case prebook
    case freeze
    case savings
    case donate
    case zeitvertrag
    case lifeGarden
    case weeklyReview

    var id: String { rawValue }

    var title: String {
        switch self {
        case .card: return "Zeitkarte"
        case .pay: return "Bezahlen"
        case .ledger: return "Kontoauszug"
        case .today: return "Tageslimit"
        case .session: return "Aktive Session"
        case .credit: return "Kredit"
        case .prebook: return "PRE-BOOKING"
        case .freeze: return "Einfrieren"
        case .savings: return "Sparkonto"
        case .donate: return "Spenden"
        case .zeitvertrag: return "Zeitvertrag"
        case .lifeGarden: return "Life Garden"
        case .weeklyReview: return "Wochenrückblick"
        }
    }

    var subtitle: String {
        switch self {
        case .card: return "Kontostand & Kartenshop"
        case .pay: return "1 / 5 / 10 Minuten"
        case .ledger: return "Letzte Buchungen"
        case .today: return "Verbrauch & Rest"
        case .session: return "Countdown & Storno"
        case .credit: return "Offene Schuld"
        case .prebook: return "Einlösbare Vorbestellung"
        case .freeze: return "Konto sperren"
        case .savings: return "Minuten zur Seite legen"
        case .donate: return "Minuten bewusst abgeben"
        case .zeitvertrag: return "Selbstverpflichtung"
        case .lifeGarden: return "Pflanze pflegen"
        case .weeklyReview: return "Ausgabe · Quests · Streak"
        }
    }

    var systemImage: String {
        switch self {
        case .card: return "creditcard.fill"
        case .pay: return "wave.3.right"
        case .ledger: return "list.bullet.rectangle"
        case .today: return "chart.bar.fill"
        case .session: return "timer"
        case .credit: return "banknote"
        case .prebook: return "calendar.badge.clock"
        case .freeze: return "snowflake"
        case .savings: return "building.columns.fill"
        case .donate: return "heart.fill"
        case .zeitvertrag: return "doc.text.fill"
        case .lifeGarden: return "leaf.fill"
        case .weeklyReview: return "calendar"
        }
    }

    /// Card → Limit → Pay → Ledger. Garden/week are optional.
    static let defaultEnabled: [HomeWidgetKind] = [
        .card, .today, .pay, .ledger
    ]

    static let defaultHidden: [HomeWidgetKind] = [
        .session, .credit, .prebook, .freeze, .savings, .donate, .zeitvertrag, .lifeGarden, .weeklyReview
    ]
}

enum HomeLayoutStore {
    static let storageKey = "timepay.home.widgets"
    private static let versionKey = "timepay.home.widgets.version"
    private static let currentVersion = 3

    static func migrateIfNeeded() {
        let v = UserDefaults.standard.integer(forKey: versionKey)
        guard v < currentVersion else { return }
        enabledOrdered = HomeWidgetKind.defaultEnabled
        UserDefaults.standard.set(currentVersion, forKey: versionKey)
    }

    static var enabledOrdered: [HomeWidgetKind] {
        get {
            migrateIfNeeded()
            let raw = UserDefaults.standard.string(forKey: storageKey) ?? ""
            if raw.isEmpty {
                return HomeWidgetKind.defaultEnabled
            }
            let parts = raw.split(separator: ",").map(String.init)
            var seen = Set<HomeWidgetKind>()
            var out: [HomeWidgetKind] = []
            for p in parts {
                // Drop removed "tools" widget from older layouts.
                if p == "tools" { continue }
                guard let kind = HomeWidgetKind(rawValue: p), !seen.contains(kind) else { continue }
                seen.insert(kind)
                out.append(kind)
            }
            return out.isEmpty ? HomeWidgetKind.defaultEnabled : out
        }
        set {
            UserDefaults.standard.set(newValue.map(\.rawValue).joined(separator: ","), forKey: storageKey)
            UserDefaults.standard.set(currentVersion, forKey: versionKey)
        }
    }

    static func isEnabled(_ kind: HomeWidgetKind) -> Bool {
        enabledOrdered.contains(kind)
    }

    static func toggle(_ kind: HomeWidgetKind, on: Bool) {
        var list = enabledOrdered
        if on {
            if !list.contains(kind) { list.append(kind) }
        } else {
            list.removeAll { $0 == kind }
        }
        enabledOrdered = list
    }

    static func move(from: IndexSet, to: Int) {
        var list = enabledOrdered
        list.move(fromOffsets: from, toOffset: to)
        enabledOrdered = list
    }

    static func reset() {
        enabledOrdered = HomeWidgetKind.defaultEnabled
    }
}

enum HomeBannerPriority {
    case session
    case creditDue
    case prebook
    case creditOpen
    case none

    static func resolve(
        hasSession: Bool,
        creditDueToday: Bool,
        hasPrebook: Bool,
        hasCreditOpen: Bool
    ) -> HomeBannerPriority {
        if hasSession { return .session }
        if creditDueToday { return .creditDue }
        if hasPrebook { return .prebook }
        if hasCreditOpen { return .creditOpen }
        return .none
    }
}
