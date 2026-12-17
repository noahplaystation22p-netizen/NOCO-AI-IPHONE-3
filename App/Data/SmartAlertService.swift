import Foundation
import SwiftData
import UserNotifications

/// Individually configurable low-limit / low-balance alerts.
@MainActor
enum SmartAlertService {
    struct Slot: Equatable, Identifiable {
        var minutes: Int
        var enabled: Bool
        var id: String { "\(minutes)-\(enabled)" }
    }

    private static let dailyKey = "timepay.smartAlert.dailySlots"
    private static let balanceKey = "timepay.smartAlert.balanceSlots"
    private static let prevRemainingKey = "timepay.smartAlert.prevRemaining"
    private static let prevBalanceKey = "timepay.smartAlert.prevBalance"
    private static let firedPrefix = "timepay.smartAlert.fired."
    private static let schemaKey = "timepay.smartAlert.schema"
    private static let slotCap = 5
    /// More thresholds by default — early warning + late warning.
    private static let defaultsDaily = [30, 20, 15, 10, 5]
    private static let defaultsBalance = [40, 25, 15, 10, 5]

    // MARK: - Settings

    static var dailySlots: [Slot] {
        get {
            migrateSchemaIfNeeded()
            return loadSlots(key: dailyKey, fallback: defaultsDaily)
        }
        set { saveSlots(newValue, key: dailyKey) }
    }

    static var balanceSlots: [Slot] {
        get {
            migrateSchemaIfNeeded()
            return loadSlots(key: balanceKey, fallback: defaultsBalance)
        }
        set { saveSlots(newValue, key: balanceKey) }
    }

    static func updateDaily(at index: Int, minutes: Int? = nil, enabled: Bool? = nil) {
        var slots = dailySlots
        guard slots.indices.contains(index) else { return }
        if let minutes { slots[index].minutes = min(120, max(1, minutes)) }
        if let enabled { slots[index].enabled = enabled }
        dailySlots = slots
    }

    static func updateBalance(at index: Int, minutes: Int? = nil, enabled: Bool? = nil) {
        var slots = balanceSlots
        guard slots.indices.contains(index) else { return }
        if let minutes { slots[index].minutes = min(120, max(1, minutes)) }
        if let enabled { slots[index].enabled = enabled }
        balanceSlots = slots
    }

    // MARK: - Evaluate after spend / balance change

    static func evaluate(in context: ModelContext) {
        TimepayNotifier.requestPermissionIfNeeded()
        let remaining = PaymentService.shared.dailyRemaining(in: context)
        let balance = PaymentService.shared.balance(in: context)
        let day = PaymentService.dayKey(for: Date())

        let defaults = UserDefaults.standard
        let hasPrevRem = defaults.object(forKey: prevRemainingKey) != nil
        let hasPrevBal = defaults.object(forKey: prevBalanceKey) != nil
        let prevRem = hasPrevRem ? defaults.integer(forKey: prevRemainingKey) : remaining
        let prevBal = hasPrevBal ? defaults.integer(forKey: prevBalanceKey) : balance

        if hasPrevRem {
            for slot in dailySlots where slot.enabled {
                if prevRem > slot.minutes, remaining <= slot.minutes {
                    fireIfNeeded(
                        kind: "daily",
                        threshold: slot.minutes,
                        day: day,
                        title: "Tageslimit",
                        body: "Nur noch \(remaining) Min vom Tageslimit übrig (Schwelle \(slot.minutes))."
                    )
                }
            }
        }

        if hasPrevBal {
            for slot in balanceSlots where slot.enabled {
                if prevBal > slot.minutes, balance <= slot.minutes {
                    fireIfNeeded(
                        kind: "balance",
                        threshold: slot.minutes,
                        day: day,
                        title: "Kontostand",
                        body: "Nur noch \(balance) Min auf dem Konto (Schwelle \(slot.minutes))."
                    )
                }
            }
        }

        defaults.set(remaining, forKey: prevRemainingKey)
        defaults.set(balance, forKey: prevBalanceKey)
    }

    // MARK: - Private

    private static func migrateSchemaIfNeeded() {
        let defaults = UserDefaults.standard
        let schema = defaults.integer(forKey: schemaKey)
        guard schema < 2 else { return }
        // Expand from 3 → 5 slots once; keep existing first three if present.
        let daily = loadSlotsRaw(key: dailyKey, fallback: defaultsDaily, cap: slotCap)
        let balance = loadSlotsRaw(key: balanceKey, fallback: defaultsBalance, cap: slotCap)
        saveSlots(daily, key: dailyKey)
        saveSlots(balance, key: balanceKey)
        defaults.set(2, forKey: schemaKey)
    }

    private static func fireIfNeeded(
        kind: String,
        threshold: Int,
        day: String,
        title: String,
        body: String
    ) {
        let firedKey = "\(firedPrefix)\(kind).\(threshold).\(day)"
        let defaults = UserDefaults.standard
        if defaults.bool(forKey: firedKey) { return }
        defaults.set(true, forKey: firedKey)

        let id = "timepay.smartAlert.\(kind).\(threshold).\(day)"
        let content = UNMutableNotificationContent()
        content.title = "TIMEPAY · \(title)"
        content.body = body
        content.sound = .default
        content.userInfo = ["timepay": "smart-alert", "kind": kind, "threshold": threshold]
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 0.4, repeats: false)
        UNUserNotificationCenter.current().add(
            UNNotificationRequest(identifier: id, content: content, trigger: trigger)
        )
    }

    private static func loadSlots(key: String, fallback: [Int]) -> [Slot] {
        loadSlotsRaw(key: key, fallback: fallback, cap: slotCap)
    }

    private static func loadSlotsRaw(key: String, fallback: [Int], cap: Int) -> [Slot] {
        guard let raw = UserDefaults.standard.string(forKey: key), !raw.isEmpty else {
            return fallback.prefix(cap).map { Slot(minutes: $0, enabled: true) }
        }
        let parts = raw.split(separator: ",")
        var slots: [Slot] = []
        for part in parts.prefix(cap) {
            let bits = part.split(separator: ":")
            guard let m = Int(bits[0]) else { continue }
            let on = bits.count < 2 || bits[1] != "0"
            slots.append(Slot(minutes: min(120, max(1, m)), enabled: on))
        }
        while slots.count < min(cap, fallback.count) {
            let m = fallback[safe: slots.count] ?? max(1, 10 - slots.count * 5)
            slots.append(Slot(minutes: max(1, m), enabled: true))
        }
        return Array(slots.prefix(cap))
    }

    private static func saveSlots(_ slots: [Slot], key: String) {
        let encoded = slots.prefix(slotCap).map { "\($0.minutes):\($0.enabled ? 1 : 0)" }.joined(separator: ",")
        UserDefaults.standard.set(encoded, forKey: key)
    }
}

private extension Array {
    subscript(safe index: Int) -> Element? {
        indices.contains(index) ? self[index] : nil
    }
}
