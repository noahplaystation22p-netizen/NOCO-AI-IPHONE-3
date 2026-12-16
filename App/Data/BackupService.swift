import Foundation
import SwiftData

struct TimepayBackup: Codable {
    var version: Int
    var exportedAt: Date
    var balanceMinutes: Int
    var cardNumber: String
    var selectedCardId: String
    var ownedCardIds: String
    var settings: SettingsSnapshot
    var transactions: [TransactionSnapshot]
    /// Present in newer exports; omitted in older backups → restore leaves garden alone.
    var gardenPlants: [GardenPlantSnapshot]?
    var gardenInventory: [GardenInventorySnapshot]?

    struct SettingsSnapshot: Codable {
        var dailyLimitMinutes: Int
        var defaultPayMinutes: Int
        var soundEnabled: Bool
        var unlockShortcutName: String
        var unlockShortcut5Min: String
        var unlockShortcut10Min: String
        var lockShortcutName: String
        var opensUnlockShortcut: Bool
        var postPayDestination: String
        var showHowStoryOnLaunch: Bool
        var debounceSeconds: Int
        var volumeDoubleWindow: Double
        var salaryEnabled: Bool
        var salaryAmountMinutes: Int
        var salaryFrequency: String
        var salaryPayHour: Int
        var salaryWeekday: Int
        var salaryMonthDay: Int
        var questDayResetHour: Int
        var streakEnabled: Bool
        var streakCount: Int
        var streakLastDayKey: String
        var streakLastPaidDayKey: String
        var streakHistoryCSV: String
        var winterThemeOwned: Bool
        var winterThemeEnabled: Bool
        var creditPrincipalMinutes: Int
        var creditRepayMinutes: Int
        var creditOpenedAt: Double
        var creditDueAt: Double
        var creditTermDays: Int?
        var creditBaseRepayMinutes: Int?
        var creditEnforcementActive: Bool?
        var creditLastPenaltyDayKey: String?
        var creditLastEnforcementDayKey: String?
        var freezeBonusDayLedgerCSV: String?
        var requireNFCForPayment: Bool?
        var paymentCooldownSeconds: Int?
        var adaptivePayLockEnabled: Bool?
        var adaptivePayWindowSeconds: Int?
        var adaptivePayEscalationCSV: String?
        var autoSplitSalaryPercent: Int?
        var autoSplitQuestPercent: Int?
        var autoSplitFreezePercent: Int?
        var autoDonateEnabled: Bool?
        var autoDonatePaused: Bool?
        var autoDonateMode: String?
        var autoDonatePercent: Int?
        var autoDonateFixedMinutes: Int?
        var autoDonateHour: Int?
        var autoDonateLifetimeMinutes: Int?
        var activeZeitvertragId: String?
        var zeitvertragPenaltyOwed: Int?
        var dailyLimitSplitEnabled: Bool?
        var dailyLimitWeekdayMinutes: Int?
        var dailyLimitWeekendMinutes: Int?
        var salaryAdvancePeriodKey: String?
    }

    struct TransactionSnapshot: Codable {
        var amountMinutes: Int
        var kind: String
        var note: String?
        var date: Date
    }

    struct GardenPlantSnapshot: Codable {
        var id: String
        var speciesId: String
        var nickname: String
        var stageRaw: Int
        var growthPoints: Int
        var waterLevel: Int
        var lastWateredAt: Double
        var lastFertilizedAt: Double
        var lastGrowthTickAt: Double
        var potId: String
        var soilId: String
        var createdAt: Double
        var isFeatured: Bool
        var fruitCharge: Int?
        var lastHarvestAt: Double?
        var careScore: Int?
    }

    struct GardenInventorySnapshot: Codable {
        var id: String
        var itemId: String
        var quantity: Int
    }
}

struct BackupRestoreReport {
    var addedTransactions: Int
    var balance: Int
    var notes: [String]

    var message: String {
        var parts = ["Wiederhergestellt · \(balance) Min · \(addedTransactions) neue Buchungen"]
        parts.append(contentsOf: notes)
        return parts.joined(separator: " · ")
    }
}

enum BackupError: LocalizedError {
    case invalid
    case unsupportedVersion
    case noWallet

    var errorDescription: String? {
        switch self {
        case .invalid: return "Diese Datei ist kein TIMEPAY-Backup."
        case .unsupportedVersion: return "Backup-Version wird nicht unterstützt."
        case .noWallet: return "Kein Konto zum Sichern."
        }
    }
}

/// JSON snapshot of wallet, key settings, and recent ledger rows.
@MainActor
enum BackupService {
    static let version = 1
    static let transactionLimit = 200

    static func exportData(in context: ModelContext) throws -> Data {
        let backup = try makeBackup(in: context)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        return try encoder.encode(backup)
    }

    static func parse(_ data: Data) throws -> TimepayBackup {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let backup: TimepayBackup
        do {
            backup = try decoder.decode(TimepayBackup.self, from: data)
        } catch {
            throw BackupError.invalid
        }
        guard backup.version == version else { throw BackupError.unsupportedVersion }
        return backup
    }

    static func summarize(_ backup: TimepayBackup) -> String {
        var parts = [
            "\(backup.balanceMinutes) Min",
            "\(backup.transactions.count) Buchungen"
        ]
        if let plants = backup.gardenPlants {
            parts.append("\(plants.count) Pflanzen")
        }
        parts.append(backup.exportedAt.formatted(date: .abbreviated, time: .shortened))
        return parts.joined(separator: " · ")
    }

    /// Restores balance and settings. Ledger rows are added only when missing. Active locks stay put.
    @discardableResult
    static func restore(_ backup: TimepayBackup, in context: ModelContext) throws -> BackupRestoreReport {
        guard backup.version == version else { throw BackupError.unsupportedVersion }
        PaymentService.shared.ensureSeedData(in: context)
        guard let wallet = fetchWallet(in: context) else { throw BackupError.noWallet }
        let settings = PaymentService.shared.settings(in: context)

        wallet.balanceMinutes = max(0, backup.balanceMinutes)
        wallet.updatedAt = .now

        let digits = backup.cardNumber.filter(\.isNumber)
        if digits.count >= 12 {
            wallet.cardNumber = backup.cardNumber
        }

        let knownCards = Set(CardCatalog.all.map(\.id))
        var owned = wallet.ownedCardIdSet
        owned.insert("classic")
        for raw in backup.ownedCardIds.split(separator: ",") {
            let id = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            if knownCards.contains(id) { owned.insert(id) }
        }
        wallet.ownedCardIds = owned.sorted().joined(separator: ",")
        let selected = backup.selectedCardId == "winter" ? "classic" : backup.selectedCardId
        if knownCards.contains(selected), wallet.ownsCard(selected) {
            wallet.selectedCardId = selected
        }

        var notes = applySettings(backup.settings, to: settings, in: context)
        let added = mergeTransactions(backup.transactions, in: context)
        if let gardenNote = applyGarden(
            plants: backup.gardenPlants,
            inventory: backup.gardenInventory,
            in: context
        ) {
            notes.append(gardenNote)
        }
        try? context.save()
        PaymentService.shared.syncSharedBalance(in: context)
        CreditService.rescheduleCreditIfNeeded(in: context)
        LifeGardenService.tickGrowth(in: context)

        return BackupRestoreReport(
            addedTransactions: added,
            balance: wallet.balanceMinutes,
            notes: notes
        )
    }

    // MARK: - Private

    private static func makeBackup(in context: ModelContext) throws -> TimepayBackup {
        PaymentService.shared.ensureSeedData(in: context)
        guard let wallet = fetchWallet(in: context) else { throw BackupError.noWallet }
        let s = PaymentService.shared.settings(in: context)
        let txs = PaymentService.shared.recentTransactions(in: context, limit: transactionLimit)
        let plants = LifeGardenService.allPlants(in: context)
        let inventory = (try? context.fetch(FetchDescriptor<GardenInventoryItem>())) ?? []
        return TimepayBackup(
            version: version,
            exportedAt: Date(),
            balanceMinutes: wallet.balanceMinutes,
            cardNumber: wallet.cardNumber,
            selectedCardId: wallet.selectedCardId,
            ownedCardIds: wallet.ownedCardIds,
            settings: TimepayBackup.SettingsSnapshot(settings: s),
            transactions: txs.map {
                TimepayBackup.TransactionSnapshot(
                    amountMinutes: $0.amountMinutes,
                    kind: $0.kind,
                    note: $0.note,
                    date: $0.createdAt
                )
            },
            gardenPlants: plants.map { plant in
                TimepayBackup.GardenPlantSnapshot(
                    id: plant.id.uuidString,
                    speciesId: plant.speciesId,
                    nickname: plant.nickname,
                    stageRaw: plant.stageRaw,
                    growthPoints: plant.growthPoints,
                    waterLevel: plant.waterLevel,
                    lastWateredAt: plant.lastWateredAt,
                    lastFertilizedAt: plant.lastFertilizedAt,
                    lastGrowthTickAt: plant.lastGrowthTickAt,
                    potId: plant.potId,
                    soilId: plant.soilId,
                    createdAt: plant.createdAt,
                    isFeatured: plant.isFeatured,
                    fruitCharge: plant.fruitCharge,
                    lastHarvestAt: plant.lastHarvestAt,
                    careScore: plant.careScore
                )
            },
            gardenInventory: inventory.map { row in
                TimepayBackup.GardenInventorySnapshot(
                    id: row.id.uuidString,
                    itemId: row.itemId,
                    quantity: row.quantity
                )
            }
        )
    }

    private static func applySettings(
        _ snap: TimepayBackup.SettingsSnapshot,
        to s: AppSettings,
        in context: ModelContext
    ) -> [String] {
        var notes: [String] = []
        let guardOpen = PaymentAuthorization.assertSettingsEditable(in: context).ok

        if guardOpen, !s.isDailyLimitLocked {
            s.dailyLimitMinutes = min(24 * 60, max(1, snap.dailyLimitMinutes))
        } else if !guardOpen {
            notes.append("Änderungsschutz lässt Limit und Gehalt unverändert")
        } else {
            notes.append("Tageslimit bleibt gesperrt")
        }

        if guardOpen {
            if [1, 5, 10].contains(snap.defaultPayMinutes) {
                s.defaultPayMinutes = snap.defaultPayMinutes
            }
            if !s.isSalaryLocked {
                applySalary(snap, to: s)
            } else {
                notes.append("Gehalt bleibt gesperrt")
            }
        }

        s.soundEnabled = snap.soundEnabled
        s.unlockShortcutName = snap.unlockShortcutName
        s.unlockShortcut5Min = snap.unlockShortcut5Min
        s.unlockShortcut10Min = snap.unlockShortcut10Min
        s.lockShortcutName = snap.lockShortcutName
        s.opensUnlockShortcut = snap.opensUnlockShortcut
        if !snap.postPayDestination.isEmpty {
            s.postPayDestination = snap.postPayDestination
        }
        s.showHowStoryOnLaunch = snap.showHowStoryOnLaunch
        s.debounceSeconds = min(30, max(0, snap.debounceSeconds))
        if (0.3...3).contains(snap.volumeDoubleWindow) {
            s.volumeDoubleWindow = snap.volumeDoubleWindow
        }
        s.questDayResetHour = min(23, max(0, snap.questDayResetHour))

        s.streakEnabled = snap.streakEnabled
        s.streakCount = max(0, snap.streakCount)
        s.streakLastDayKey = snap.streakLastDayKey
        s.streakLastPaidDayKey = snap.streakLastPaidDayKey
        s.streakHistoryCSV = sanitizedHistory(snap.streakHistoryCSV)

        s.winterThemeOwned = snap.winterThemeOwned
        s.winterThemeEnabled = snap.winterThemeOwned && snap.winterThemeEnabled

        s.creditPrincipalMinutes = max(0, snap.creditPrincipalMinutes)
        s.creditRepayMinutes = max(0, snap.creditRepayMinutes)
        s.creditOpenedAt = snap.creditOpenedAt
        s.creditDueAt = snap.creditDueAt
        s.creditTermDays = max(1, snap.creditTermDays ?? 1)
        s.creditBaseRepayMinutes = max(0, snap.creditBaseRepayMinutes ?? s.creditRepayMinutes)
        s.creditEnforcementActive = snap.creditEnforcementActive ?? false
        s.creditLastPenaltyDayKey = snap.creditLastPenaltyDayKey ?? ""
        s.creditLastEnforcementDayKey = snap.creditLastEnforcementDayKey ?? ""
        if s.creditRepayMinutes == 0 {
            CreditService.clearCreditMetadata(s)
        }
        s.freezeBonusDayLedgerCSV = snap.freezeBonusDayLedgerCSV ?? s.freezeBonusDayLedgerCSV
        s.requireNFCForPayment = snap.requireNFCForPayment ?? false
        if let cooldown = snap.paymentCooldownSeconds {
            s.paymentCooldownSeconds = max(0, cooldown)
        }
        s.adaptivePayLockEnabled = snap.adaptivePayLockEnabled ?? false
        if let window = snap.adaptivePayWindowSeconds {
            s.adaptivePayWindowSeconds = AdaptivePayLock.clampWindow(window)
        }
        if let csv = snap.adaptivePayEscalationCSV, !csv.isEmpty {
            s.adaptivePayEscalationCSV = AdaptivePayLock.encodeSteps(AdaptivePayLock.parseSteps(csv))
        }
        if !s.adaptivePayLockEnabled {
            s.adaptivePayLockUntil = 0
            s.adaptivePayStrikeCount = 0
        }
        s.autoSplitSalaryPercent = TimepayAutomation.clampPercent(snap.autoSplitSalaryPercent ?? s.autoSplitSalaryPercent)
        s.autoSplitQuestPercent = TimepayAutomation.clampPercent(snap.autoSplitQuestPercent ?? s.autoSplitQuestPercent)
        s.autoSplitFreezePercent = TimepayAutomation.clampPercent(snap.autoSplitFreezePercent ?? s.autoSplitFreezePercent)
        s.autoDonateEnabled = snap.autoDonateEnabled ?? false
        s.autoDonatePaused = snap.autoDonatePaused ?? false
        if let mode = snap.autoDonateMode, ["percent", "fixed"].contains(mode) {
            s.autoDonateMode = mode
        }
        if let p = snap.autoDonatePercent {
            s.autoDonatePercent = TimepayAutomation.clampPercent(p)
        }
        if let f = snap.autoDonateFixedMinutes {
            s.autoDonateFixedMinutes = max(0, f)
        }
        if let h = snap.autoDonateHour {
            s.autoDonateHour = min(23, max(0, h))
        }
        if let life = snap.autoDonateLifetimeMinutes {
            s.autoDonateLifetimeMinutes = max(0, life)
        }
        if let zvId = snap.activeZeitvertragId {
            s.activeZeitvertragId = zvId
        }
        if let owed = snap.zeitvertragPenaltyOwed {
            s.zeitvertragPenaltyOwed = max(0, owed)
        }
        if let split = snap.dailyLimitSplitEnabled {
            s.dailyLimitSplitEnabled = split
        }
        if let wd = snap.dailyLimitWeekdayMinutes {
            s.dailyLimitWeekdayMinutes = min(600, max(10, wd))
        }
        if let we = snap.dailyLimitWeekendMinutes {
            s.dailyLimitWeekendMinutes = min(600, max(10, we))
        }
        if let adv = snap.salaryAdvancePeriodKey {
            s.salaryAdvancePeriodKey = adv
        }
        return notes
    }

    private static func applySalary(_ snap: TimepayBackup.SettingsSnapshot, to s: AppSettings) {
        guard ["daily", "weekly", "monthly"].contains(snap.salaryFrequency) else { return }
        s.salaryEnabled = snap.salaryEnabled
        s.salaryAmountMinutes = max(0, snap.salaryAmountMinutes)
        s.salaryFrequency = snap.salaryFrequency
        s.salaryPayHour = min(23, max(0, snap.salaryPayHour))
        s.salaryWeekday = min(7, max(1, snap.salaryWeekday))
        s.salaryMonthDay = min(31, max(1, snap.salaryMonthDay))
    }

    private static func sanitizedHistory(_ csv: String) -> String {
        let keys = csv
            .split(separator: ",")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { $0.count == 10 && $0.contains("-") }
        return keys.suffix(60).joined(separator: ",")
    }

    private static func mergeTransactions(_ rows: [TimepayBackup.TransactionSnapshot], in context: ModelContext) -> Int {
        let existing = (try? context.fetch(FetchDescriptor<LedgerTransaction>())) ?? []
        var seen = Set(existing.map { signature(kind: $0.kind, amount: $0.amountMinutes, note: $0.note, date: $0.createdAt) })
        var added = 0
        for tx in rows.prefix(400) where tx.amountMinutes > 0 {
            let kindRaw = tx.kind == TransactionKind.credit.rawValue ? TransactionKind.credit.rawValue : TransactionKind.debit.rawValue
            let note = tx.note.map { String($0.prefix(240)) }
            let key = signature(kind: kindRaw, amount: tx.amountMinutes, note: note, date: tx.date)
            guard seen.insert(key).inserted else { continue }
            context.insert(LedgerTransaction(
                kind: kindRaw == TransactionKind.credit.rawValue ? .credit : .debit,
                amountMinutes: tx.amountMinutes,
                status: .posted,
                source: .manual,
                note: note,
                createdAt: tx.date
            ))
            added += 1
        }
        return added
    }

    /// When snapshot arrays are present, replace local garden state. Nil = leave as-is (old backups).
    private static func applyGarden(
        plants: [TimepayBackup.GardenPlantSnapshot]?,
        inventory: [TimepayBackup.GardenInventorySnapshot]?,
        in context: ModelContext
    ) -> String? {
        guard plants != nil || inventory != nil else { return nil }

        if let plants {
            let existing = (try? context.fetch(FetchDescriptor<GardenPlant>())) ?? []
            for plant in existing { context.delete(plant) }
            var featuredSeen = false
            for snap in plants.prefix(40) {
                guard LifeGardenCatalog.species(snap.speciesId) != nil else { continue }
                let plant = GardenPlant(
                    id: UUID(uuidString: snap.id) ?? UUID(),
                    speciesId: snap.speciesId,
                    nickname: String(snap.nickname.prefix(40)),
                    potId: snap.potId.isEmpty ? "pot.clay" : snap.potId,
                    soilId: snap.soilId.isEmpty ? "soil.basic" : snap.soilId
                )
                plant.stageRaw = min(GardenStage.blooming.rawValue, max(0, snap.stageRaw))
                plant.growthPoints = min(500, max(0, snap.growthPoints))
                plant.waterLevel = min(100, max(0, snap.waterLevel))
                plant.lastWateredAt = max(0, snap.lastWateredAt)
                plant.lastFertilizedAt = max(0, snap.lastFertilizedAt)
                plant.lastGrowthTickAt = max(0, snap.lastGrowthTickAt)
                plant.createdAt = snap.createdAt > 0 ? snap.createdAt : Date().timeIntervalSince1970
                plant.fruitCharge = min(100, max(0, snap.fruitCharge ?? 0))
                plant.lastHarvestAt = max(0, snap.lastHarvestAt ?? 0)
                plant.careScore = min(200, max(0, snap.careScore ?? 0))
                let wantFeatured = snap.isFeatured && !featuredSeen
                plant.isFeatured = wantFeatured
                if wantFeatured { featuredSeen = true }
                context.insert(plant)
            }
        }

        if let inventory {
            let existing = (try? context.fetch(FetchDescriptor<GardenInventoryItem>())) ?? []
            for row in existing { context.delete(row) }
            var seenItem = Set<String>()
            for snap in inventory.prefix(80) where snap.quantity > 0 {
                guard LifeGardenCatalog.item(snap.itemId) != nil else { continue }
                guard seenItem.insert(snap.itemId).inserted else { continue }
                context.insert(GardenInventoryItem(
                    id: UUID(uuidString: snap.id) ?? UUID(),
                    itemId: snap.itemId,
                    quantity: min(999, snap.quantity)
                ))
            }
        }

        let plantCount = plants?.count ?? LifeGardenService.allPlants(in: context).count
        let invCount = inventory?.count
            ?? ((try? context.fetch(FetchDescriptor<GardenInventoryItem>())) ?? []).count
        return "Life Garden: \(plantCount) Pflanzen · \(invCount) Inventar"
    }

    private static func signature(kind: String, amount: Int, note: String?, date: Date) -> String {
        let trimmed = (note ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        return "\(kind)|\(amount)|\(trimmed)|\(Int(date.timeIntervalSince1970.rounded()))"
    }

    private static func fetchWallet(in context: ModelContext) -> WalletState? {
        try? context.fetch(FetchDescriptor<WalletState>()).first
    }
}

private extension TimepayBackup.SettingsSnapshot {
    init(settings s: AppSettings) {
        self.init(
            dailyLimitMinutes: s.dailyLimitMinutes,
            defaultPayMinutes: s.defaultPayMinutes,
            soundEnabled: s.soundEnabled,
            unlockShortcutName: s.unlockShortcutName,
            unlockShortcut5Min: s.unlockShortcut5Min,
            unlockShortcut10Min: s.unlockShortcut10Min,
            lockShortcutName: s.lockShortcutName,
            opensUnlockShortcut: s.opensUnlockShortcut,
            postPayDestination: s.postPayDestination,
            showHowStoryOnLaunch: s.showHowStoryOnLaunch,
            debounceSeconds: s.debounceSeconds,
            volumeDoubleWindow: s.volumeDoubleWindow,
            salaryEnabled: s.salaryEnabled,
            salaryAmountMinutes: s.salaryAmountMinutes,
            salaryFrequency: s.salaryFrequency,
            salaryPayHour: s.salaryPayHour,
            salaryWeekday: s.salaryWeekday,
            salaryMonthDay: s.salaryMonthDay,
            questDayResetHour: s.questDayResetHour,
            streakEnabled: s.streakEnabled,
            streakCount: s.streakCount,
            streakLastDayKey: s.streakLastDayKey,
            streakLastPaidDayKey: s.streakLastPaidDayKey,
            streakHistoryCSV: s.streakHistoryCSV,
            winterThemeOwned: s.winterThemeOwned,
            winterThemeEnabled: s.winterThemeEnabled,
            creditPrincipalMinutes: s.creditPrincipalMinutes,
            creditRepayMinutes: s.creditRepayMinutes,
            creditOpenedAt: s.creditOpenedAt,
            creditDueAt: s.creditDueAt,
            creditTermDays: s.creditTermDays,
            creditBaseRepayMinutes: s.creditBaseRepayMinutes,
            creditEnforcementActive: s.creditEnforcementActive,
            creditLastPenaltyDayKey: s.creditLastPenaltyDayKey,
            creditLastEnforcementDayKey: s.creditLastEnforcementDayKey,
            freezeBonusDayLedgerCSV: s.freezeBonusDayLedgerCSV,
            requireNFCForPayment: s.requireNFCForPayment,
            paymentCooldownSeconds: s.paymentCooldownSeconds,
            adaptivePayLockEnabled: s.adaptivePayLockEnabled,
            adaptivePayWindowSeconds: s.adaptivePayWindowSeconds,
            adaptivePayEscalationCSV: s.adaptivePayEscalationCSV,
            autoSplitSalaryPercent: s.autoSplitSalaryPercent,
            autoSplitQuestPercent: s.autoSplitQuestPercent,
            autoSplitFreezePercent: s.autoSplitFreezePercent,
            autoDonateEnabled: s.autoDonateEnabled,
            autoDonatePaused: s.autoDonatePaused,
            autoDonateMode: s.autoDonateMode,
            autoDonatePercent: s.autoDonatePercent,
            autoDonateFixedMinutes: s.autoDonateFixedMinutes,
            autoDonateHour: s.autoDonateHour,
            autoDonateLifetimeMinutes: s.autoDonateLifetimeMinutes,
            activeZeitvertragId: s.activeZeitvertragId,
            zeitvertragPenaltyOwed: s.zeitvertragPenaltyOwed,
            dailyLimitSplitEnabled: s.dailyLimitSplitEnabled,
            dailyLimitWeekdayMinutes: s.dailyLimitWeekdayMinutes,
            dailyLimitWeekendMinutes: s.dailyLimitWeekendMinutes,
            salaryAdvancePeriodKey: s.salaryAdvancePeriodKey
        )
    }
}
