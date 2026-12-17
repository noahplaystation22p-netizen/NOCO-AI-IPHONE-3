import SwiftUI
import SwiftData

struct SettingsView: View {
    @Environment(\.modelContext) private var modelContext
    @State private var dailyLimit = 180
    @State private var defaultPay = 1
    @State private var soundEnabled = true
    @State private var soundVolume = 0.85
    @State private var paySoundId = "chime"
    @State private var declineSoundId = "reject"
    @State private var hapticProfile = "premium"
    @State private var unlock1 = ""
    @State private var unlock5 = ""
    @State private var unlock10 = ""
    @State private var lockShortcut = ""
    @State private var opensUnlockShortcut = true
    @State private var postPayDestination: PostPayDestination = .home
    @State private var showHowOnLaunch = true
    @State private var salaryEnabled = false
    @State private var salaryAmount = 60
    @State private var salaryFrequency = SalaryFrequency.weekly
    @State private var debounce = 3
    @State private var volumeWindow = 0.9
    @State private var toast = ""
    @State private var toastVisible = false
    @State private var showWhyStory = false
    @State private var showHowStory = false
    @State private var showOnboardingHub = false
    @State private var showWhatOnboarding = false
    @State private var showWhyOnboarding = false
    @State private var showFeaturesOnboarding = false
    @State private var showSavingsIntro = false
    @State private var showSavings = false
    @State private var showLimitEditor = false
    @State private var showLockEditor = false
    @State private var showDonate = false
    @State private var helpText = ""
    @State private var helpVisible = false
    @State private var helpBannerToken = UUID()
    @State private var showSalaryEditor = false
    @State private var showSalaryLockEditor = false
    @State private var showQuestDayReset = false
    @State private var showFreezeGate = false
    @State private var showFreezeStory = false
    @State private var showSchedule = false
    @State private var showCooling = false
    @State private var showCooldown = false
    @State private var showGlobalGuard = false
    @State private var showPreBooking = false
    @State private var showCredit = false
    @State private var showBackup = false
    @State private var showAutoSplit = false
    @State private var showAutoDonate = false
    @State private var showZeitvertrag = false
    @State private var showLifeGarden = false
    @State private var showSalaryAdvance = false
    @State private var showSmartAlerts = false
    @State private var showLuckWheel = false

    var body: some View {
        settingsScroll
            .overlay(alignment: .top) { helpBannerOverlay }
            .onAppear { load() }
            .onDisappear { autosave() }
            .modifier(SettingsAutosaveModifier(
                soundEnabled: $soundEnabled,
                soundVolume: $soundVolume,
                paySoundId: $paySoundId,
                declineSoundId: $declineSoundId,
                hapticProfile: $hapticProfile,
                debounce: $debounce,
                volumeWindow: $volumeWindow,
                unlock1: $unlock1,
                unlock5: $unlock5,
                unlock10: $unlock10,
                lockShortcut: $lockShortcut,
                opensUnlockShortcut: $opensUnlockShortcut,
                postPayDestination: $postPayDestination,
                showHowOnLaunch: $showHowOnLaunch,
                defaultPay: $defaultPay,
                onSave: { autosave() }
            ))
            .modifier(SettingsStorySheetsModifier(
                showOnboardingHub: $showOnboardingHub,
                showWhatOnboarding: $showWhatOnboarding,
                showWhyOnboarding: $showWhyOnboarding,
                showFeaturesOnboarding: $showFeaturesOnboarding,
                showWhyStory: $showWhyStory,
                showHowStory: $showHowStory,
                showFreezeStory: $showFreezeStory
            ))
            .modifier(SettingsWalletSheetsModifier(
                modelContext: modelContext,
                showSavingsIntro: $showSavingsIntro,
                showSavings: $showSavings,
                showCredit: $showCredit,
                showBackup: $showBackup,
                showDonate: $showDonate,
                showPreBooking: $showPreBooking,
                showAutoSplit: $showAutoSplit,
                showAutoDonate: $showAutoDonate,
                showZeitvertrag: $showZeitvertrag,
                showLifeGarden: $showLifeGarden,
                showSalaryAdvance: $showSalaryAdvance,
                onSavingsOpened: {
                    showSavingsIntro = false
                    showSavings = true
                    flash("Sparkonto eröffnet")
                },
                onSavingsCancel: { showSavingsIntro = false }
            ))
            .sheet(isPresented: $showSmartAlerts) {
                SmartAlertsSettingsView()
                    .presentationDetents([.large])
            }
            .sheet(isPresented: $showLuckWheel) {
                LuckWheelView()
                    .presentationDetents([.large])
            }
            .modifier(SettingsGuardSheetsModifier(
                modelContext: modelContext,
                dailyLimit: $dailyLimit,
                salaryEnabled: $salaryEnabled,
                salaryAmount: $salaryAmount,
                salaryFrequency: $salaryFrequency,
                showLimitEditor: $showLimitEditor,
                showLockEditor: $showLockEditor,
                showSalaryEditor: $showSalaryEditor,
                showQuestDayReset: $showQuestDayReset,
                showSalaryLockEditor: $showSalaryLockEditor,
                showFreezeGate: $showFreezeGate,
                showSchedule: $showSchedule,
                showCooling: $showCooling,
                showCooldown: $showCooldown,
                showGlobalGuard: $showGlobalGuard,
                flash: { flash($0) }
            ))
    }

    private var helpBannerOverlay: some View {
        Group {
            if helpVisible {
                Text(helpText)
                    .font(.system(size: 14, weight: .semibold, design: .rounded))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .overlay {
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .strokeBorder(TimepayTheme.accentCyan.opacity(0.35), lineWidth: 1)
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 6)
                    .transition(.move(edge: .top).combined(with: .opacity))
                    .accessibilityAddTraits(.isStaticText)
            }
        }
    }

    private var salarySettingsPrepared: AppSettings {
        let s = PaymentService.shared.settings(in: modelContext)
        _ = s.applyPendingSalaryLockIfDue()
        return s
    }

    private var creditSubtitle: String {
        if let debt = CreditService.openDebt(in: modelContext) {
            return "Offen: \(debt.repay) Min"
        }
        let a = CreditService.assessment(in: modelContext)
        return "\(a.tier.title) · Score \(a.score)"
    }

    private var cooldownSettingsSubtitle: String {
        if let msg = ZeitvertragService.isSettingLocked(.paymentCooldown, in: modelContext)
            ?? ZeitvertragService.isSettingLocked(.adaptiveLock, in: modelContext) {
            return msg
        }
        let s = PaymentService.shared.settings(in: modelContext)
        let fixed = PaymentService.lockLabel(s.paymentCooldownSeconds)
        if s.adaptivePayLockEnabled {
            return "\(fixed) · Adaptiv an"
        }
        return fixed
    }

    private func contractBadge(_ key: ZeitvertragLockKey) -> String? {
        ZeitvertragService.isSettingLocked(key, in: modelContext)
    }

    private var settingsScroll: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 14) {
                settingsHeader
                if let lockLine = activeLocksLine {
                    Text(lockLine)
                        .font(.system(size: 13, weight: .semibold, design: .rounded))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(
                            Capsule()
                                .fill(TimepayTheme.accentCyan.opacity(0.18))
                                .overlay(Capsule().strokeBorder(TimepayTheme.accentCyan.opacity(0.45), lineWidth: 1))
                        )
                }
                kontoOverviewStrip

                kontoGroupLabel("Täglich")
                earnSection

                kontoGroupLabel("Kontrolle")
                controlSection

                kontoGroupLabel("Geld")
                moneySection
                automationSection

                kontoGroupLabel("Extras")
                extrasSection
                alertsSection

                kontoGroupLabel("Bezahlen & Geräte")
                paySection
                soundSection
                shortcutsSection

                kontoGroupLabel("App")
                dataSection
                aboutSection
                if toastVisible {
                    Text(toast)
                        .font(.system(size: 13, weight: .semibold, design: .rounded))
                        .foregroundStyle(TimepayTheme.success)
                        .frame(maxWidth: .infinity)
                }
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 88)
        }
    }

    private var settingsHeader: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Konto")
                .font(.system(size: 32, weight: .bold, design: .rounded))
                .foregroundStyle(.white)
            Text("Tippe eine Zeile zum Öffnen · ? = kurze Hilfe")
                .font(.system(size: 13, weight: .medium, design: .rounded))
                .foregroundStyle(TimepayTheme.textSecondary)
        }
        .padding(.top, 8)
    }

    /// Clear “Was ist gesperrt?” when Global Guard / Zeitvertrag / Strafe is active.
    private var activeLocksLine: String? {
        var parts: [String] = []
        let s = PaymentService.shared.settings(in: modelContext)
        if s.isGlobalGuardActive {
            parts.append("Änderungsschutz")
        }
        if let c = ZeitvertragService.activeContract(in: modelContext) {
            parts.append("Zeitvertrag (\(PaymentService.lockLabel(c.remainingSeconds)))")
        }
        if let p = ZeitvertragService.openPenaltyContract(in: modelContext), p.penaltyOwed > 0 {
            parts.append("Strafe \(p.penaltyOwed) Min")
        } else if s.zeitvertragPenaltyOwed > 0 {
            parts.append("Strafe \(s.zeitvertragPenaltyOwed) Min")
        }
        guard !parts.isEmpty else { return nil }
        return "Was ist gesperrt? · " + parts.joined(separator: " · ")
    }

    /// Sparkonto, Kredit, Spenden, Vorausbuchung.
    private var moneySection: some View {
        CollapsibleSettingsSection(
            title: "Mein Geld",
            subtitle: "Sparen · Kredit · Spenden · Vorausplanen",
            icon: "creditcard.fill",
            storageKey: "timepay.konto.money.v2",
            defaultExpanded: false
        ) {
            helpable("Minuten sicher weglegen.") {
                Group {
                    if PaymentService.shared.isSavingsOpen(in: modelContext) {
                        Button { showSavings = true } label: {
                            settingsNavRow(
                                icon: "lock.rectangle.stack.fill",
                                title: "Sparkonto",
                                subtitle: "\(PaymentService.shared.savingsBalance(in: modelContext)) Min"
                            )
                        }
                        .buttonStyle(.plain)
                    } else {
                        Button { showSavingsIntro = true } label: {
                            settingsNavRow(
                                icon: "lock.rectangle.stack.fill",
                                title: "Sparkonto eröffnen",
                                subtitle: "Tresor für Minuten"
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            softDivider
            helpable("Minuten leihen, später teurer zurückzahlen.") {
                Button { showCredit = true } label: {
                    settingsNavRow(
                        icon: "banknote.fill",
                        title: "Kredit",
                        subtitle: creditSubtitle
                    )
                }
                .buttonStyle(.plain)
            }
            softDivider
            helpable("Minuten endgültig abgeben (symbolisch).") {
                Button { showDonate = true } label: {
                    settingsNavRow(
                        icon: "heart.fill",
                        title: "Spenden",
                        subtitle: "Fürs echte Leben"
                    )
                }
                .buttonStyle(.plain)
            }
            softDivider
            helpable("Zeit im Voraus buchen — oft günstiger.") {
                Button { showPreBooking = true } label: {
                    settingsNavRow(
                        icon: "calendar.badge.plus",
                        title: "Vorausbuchung",
                        subtitle: "\(PreBookingPricing.discountPercent) % Rabatt"
                    )
                }
                .buttonStyle(.plain)
            }
        }
    }

    /// Gehalt, Quests-Tag, Limit, Streak.
    private var earnSection: some View {
        CollapsibleSettingsSection(
            title: "Verdienen",
            subtitle: "Gehalt · Limit · Streak · Quest-Tag",
            icon: "chart.line.uptrend.xyaxis",
            storageKey: "timepay.konto.earn.v2",
            defaultExpanded: false
        ) {
            helpable("Regelmäßige Minuten aufs Konto.") {
                salaryBlock
            }
            softDivider
            helpable("So viel darfst du pro Tag ausgeben.") {
                dailyLimitBlock
            }
            softDivider
            helpable("Bonus, wenn du Quests und Limit schaffst.") {
                Toggle(isOn: Binding(
                    get: { PaymentService.shared.settings(in: modelContext).streakEnabled },
                    set: { on in
                        let s = PaymentService.shared.settings(in: modelContext)
                        s.streakEnabled = on
                        try? modelContext.save()
                        flash(on ? "Streak an" : "Streak aus")
                    }
                )) {
                    VStack(alignment: .leading, spacing: 2) {
                        Label("Tages-Streak", systemImage: "flame.fill")
                            .font(.system(size: 15, weight: .semibold, design: .rounded))
                            .foregroundStyle(.white)
                        Text(streakStatusLine)
                            .font(.system(size: 12, weight: .medium, design: .rounded))
                            .foregroundStyle(TimepayTheme.textSecondary)
                    }
                }
                .tint(TimepayTheme.accentCyan)
            }
            softDivider
            helpable("Ab wann ein neuer Quest-Tag beginnt.") {
                questDayBlock
            }
        }
    }

    private var streakStatusLine: String {
        let s = PaymentService.shared.settings(in: modelContext)
        return s.streakCount > 0 ? "Aktuell \(s.streakCount) Tage" : "Noch keine Serie"
    }

    /// Freeze, Zeitplan, Cooling, Cooldown, Änderungsschutz.
    private var controlSection: some View {
        CollapsibleSettingsSection(
            title: "Selbstkontrolle",
            subtitle: "Freeze · Pausen · Sperren · Schutz",
            icon: "hand.raised.fill",
            storageKey: "timepay.konto.control.v2",
            defaultExpanded: false
        ) {
            helpable("Pay & Unlock für eine Dauer sperren — danach Bonus.") {
                Button { showFreezeGate = true } label: {
                    settingsNavRow(
                        icon: "snowflake",
                        title: "Konto einfrieren",
                        subtitle: PaymentService.shared.isAccountFrozen(in: modelContext)
                            ? "Läuft gerade"
                            : "Pause vom Handy"
                    )
                }
                .buttonStyle(.plain)
                .disabled(PaymentService.shared.isAccountFrozen(in: modelContext))
            }
            softDivider
            helpable("Feste Uhrzeiten ohne Auszahlung.") {
                Button { showSchedule = true } label: {
                    settingsNavRow(
                        icon: "calendar.badge.clock",
                        title: "Zeitplan",
                        subtitle: contractBadge(.schedule)
                            ?? FreezeScheduleEngine.activeSchedule(in: modelContext).map { "Jetzt: \($0.title)" }
                            ?? "z. B. Schule oder Lernen"
                    )
                }
                .buttonStyle(.plain)
            }
            softDivider
            helpable("Warten, bevor du bestätigen kannst.") {
                Button { showCooling = true } label: {
                    settingsNavRow(
                        icon: "hourglass",
                        title: "Bedenkzeit",
                        subtitle: contractBadge(.cooling) ?? "Vor dem Bezahlen"
                    )
                }
                .buttonStyle(.plain)
            }
            softDivider
            helpable("Pause nach dem Bezahlen — fest oder steigend.") {
                Button { showCooldown = true } label: {
                    settingsNavRow(
                        icon: "timer",
                        title: "Nach dem Bezahlen warten",
                        subtitle: cooldownSettingsSubtitle
                    )
                }
                .buttonStyle(.plain)
            }
            softDivider
            helpable("Wichtige Regeln vor impulsiven Änderungen schützen.") {
                Button { showGlobalGuard = true } label: {
                    settingsNavRow(
                        icon: PaymentService.shared.settings(in: modelContext).isGlobalGuardActive
                            ? "lock.shield.fill" : "lock.shield",
                        title: "Änderungsschutz",
                        subtitle: PaymentService.shared.settings(in: modelContext).isGlobalGuardActive
                            ? "An — Einstellungen gesperrt"
                            : "Regeln festziehen"
                    )
                }
                .buttonStyle(.plain)
            }
            softDivider
            helpable("Selbstverpflichtung für mehrere Tage — Belohnung oder Strafe.") {
                Button { showZeitvertrag = true } label: {
                    settingsNavRow(
                        icon: "doc.text.fill",
                        title: "Zeitverträge",
                        subtitle: zeitvertragSubtitle
                    )
                }
                .buttonStyle(.plain)
            }
        }
    }

    /// Games / fun extras — not mixed into Selbstkontrolle.
    private var extrasSection: some View {
        CollapsibleSettingsSection(
            title: "Spiel & Extras",
            subtitle: "Life Garden · Glücksrad",
            icon: "sparkles",
            storageKey: "timepay.konto.extras.v1",
            defaultExpanded: false
        ) {
            helpable("Minispiel: Pflanzen mit Minuten kaufen und pflegen.") {
                Button { showLifeGarden = true } label: {
                    settingsNavRow(
                        icon: "leaf.fill",
                        title: "Life Garden",
                        subtitle: lifeGardenSubtitle
                    )
                }
                .buttonStyle(.plain)
            }
            softDivider
            helpable("Zufallsbonus — einmal am Tag drehen.") {
                Button { showLuckWheel = true } label: {
                    settingsNavRow(
                        icon: "sparkles",
                        title: "Glücksrad",
                        subtitle: "Täglicher Dreh"
                    )
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var zeitvertragSubtitle: String {
        if let c = ZeitvertragService.activeContract(in: modelContext) {
            return "Aktiv · noch \(PaymentService.lockLabel(c.remainingSeconds))"
        }
        if let p = ZeitvertragService.openPenaltyContract(in: modelContext), p.penaltyOwed > 0 {
            return "Strafe offen: \(p.penaltyOwed) Min"
        }
        return "Regeln für eine feste Zeit"
    }

    private var lifeGardenSubtitle: String {
        if let plant = LifeGardenService.featuredPlant(in: modelContext) {
            return LifeGardenService.statusLine(for: plant)
        }
        return "Samen kaufen & pflegen"
    }

    private var salaryAdvanceSubtitle: String {
        let gate = SalaryAdvanceService.availability(in: modelContext)
        if !gate.ok { return gate.message }
        if let q = SalaryAdvanceService.quote(in: modelContext) {
            return "+\(q.grossMinutes) Min · −\(q.feeMinutes) Gebühr · nächster Payday 0"
        }
        return "Liquidität gegen Flat-Gebühr"
    }

    private var automationSection: some View {
        CollapsibleSettingsSection(
            title: "Automatik",
            subtitle: "Sparen & tägliche Spende",
            icon: "gearshape.2.fill",
            storageKey: "timepay.konto.automation"
        ) {
            helpable("Anteil neuer Minuten direkt aufs Sparkonto.") {
                Button { showAutoSplit = true } label: {
                    settingsNavRow(
                        icon: "arrow.triangle.branch",
                        title: "Auf Sparkonto verteilen",
                        subtitle: contractBadge(.autoSplit)
                            ?? TimepayAutomation.autoSplitStatusLine(
                                settings: PaymentService.shared.settings(in: modelContext)
                            )
                    )
                }
                .buttonStyle(.plain)
            }
            softDivider
            helpable("Jeden Tag automatisch Minuten abgeben.") {
                Button { showAutoDonate = true } label: {
                    settingsNavRow(
                        icon: "heart.fill",
                        title: "Tägliche Zeitspende",
                        subtitle: contractBadge(.autoDonate)
                            ?? TimepayAutomation.autoDonateStatusLine(
                                settings: PaymentService.shared.settings(in: modelContext)
                            )
                    )
                }
                .buttonStyle(.plain)
            }
        }
    }

    /// Pay-Defaults + NFC + Sounds (früher Wallet-Pay + Zahlungstechnik).
    private var alertsSection: some View {
        CollapsibleSettingsSection(
            title: "Erinnerungen",
            subtitle: "Limit · Guthaben",
            icon: "bell.badge.fill",
            storageKey: "timepay.konto.alerts",
            defaultExpanded: false
        ) {
            helpable("Wenn Tageslimit oder Kontostand niedrig werden — Schwellen einzeln wählen.") {
                Button { showSmartAlerts = true } label: {
                    settingsNavRow(
                        icon: "bell.badge",
                        title: "Smarte Erinnerungen",
                        subtitle: smartAlertsSubtitle
                    )
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var smartAlertsSubtitle: String {
        let dailyOn = SmartAlertService.dailySlots.filter(\.enabled).count
        let balOn = SmartAlertService.balanceSlots.filter(\.enabled).count
        return "Limit \(dailyOn)/5 · Konto \(balOn)/5 aktiv"
    }

    private var paySection: some View {
        CollapsibleSettingsSection(
            title: "Bezahlen",
            subtitle: "Betrag · NFC · Sound · Ziel",
            icon: "wave.3.right",
            storageKey: "timepay.konto.pay",
            defaultExpanded: false
        ) {
            helpable("Voreinstellung im Pay-Tab.") {
                Picker("Pay-Betrag", selection: $defaultPay) {
                    Text("1 Min").tag(1)
                    Text("5 Min").tag(5)
                    Text("10 Min").tag(10)
                }
                .pickerStyle(.segmented)
            }
            softDivider
            helpable("Wohin nach erfolgreicher Zahlung?") {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Danach")
                        .font(.system(size: 15, weight: .semibold, design: .rounded))
                        .foregroundStyle(.white)
                    Picker("Ziel", selection: $postPayDestination) {
                        ForEach(PostPayDestination.allCases) { dest in
                            Text(dest.title).tag(dest)
                        }
                    }
                    .pickerStyle(.menu)
                    .tint(TimepayTheme.accentCyan)
                }
            }
            softDivider
            helpable("Pay erst nach NFC-Scan. Kurzbefehle bleiben möglich.") {
                Toggle(isOn: Binding(
                    get: { PaymentService.shared.settings(in: modelContext).requireNFCForPayment },
                    set: { newValue in
                        let s = PaymentService.shared.settings(in: modelContext)
                        s.requireNFCForPayment = newValue
                        try? modelContext.save()
                        PaymentHaptics.soft()
                    }
                )) {
                    Text("Nur mit NFC zahlen")
                        .foregroundStyle(.white)
                }
                .tint(TimepayTheme.accentCyan)
            }
            if PaymentService.shared.settings(in: modelContext).winterThemeOwned
                || PaymentService.shared.fetchWalletOwnsWinter(in: modelContext) {
                softDivider
                Toggle(isOn: Binding(
                    get: { PaymentService.shared.settings(in: modelContext).winterThemeEnabled },
                    set: { WinterThemeStore.setEnabled($0, in: modelContext) }
                )) {
                    Text("Winter-Optik")
                        .foregroundStyle(.white)
                }
                .tint(TimepayTheme.accentCyan)
            }
        }
    }

    private var soundSection: some View {
        CollapsibleSettingsSection(
            title: "Sound & Haptik",
            subtitle: "Chime · Cash · Vibration",
            icon: "speaker.wave.2.fill",
            storageKey: "timepay.konto.sound.v1",
            defaultExpanded: false
        ) {
            payTechControls
        }
    }

    private func kontoGroupLabel(_ title: String) -> some View {
        Text(title.uppercased())
            .font(.system(size: 11, weight: .bold, design: .rounded))
            .tracking(1.1)
            .foregroundStyle(TimepayTheme.textSecondary)
            .padding(.top, 8)
            .padding(.horizontal, 4)
    }

    private var shortcutsSection: some View {
        CollapsibleSettingsSection(
            title: "Kurzbefehle",
            subtitle: "Unlock & Sperren",
            icon: "link",
            storageKey: "timepay.settings.shortcutsExpanded",
            defaultExpanded: false
        ) {
            shortcutField(title: "1 Minute", text: $unlock1, hint: "Jomo Unlock 1 Min")
            softDivider
            shortcutField(title: "5 Minuten", text: $unlock5, hint: "Jomo Unlock 5 Min")
            softDivider
            shortcutField(title: "10 Minuten", text: $unlock10, hint: "Jomo Unlock 10 Min")
            softDivider
            shortcutField(title: "Sperren (Storno)", text: $lockShortcut, hint: "Jomo Lock / Blockieren")
            softDivider
            Toggle(isOn: $opensUnlockShortcut) {
                Text("Unlock aus TIMEPAY").foregroundStyle(.white)
            }
            .tint(TimepayTheme.accentCyan)
            Button {
                PaymentService.shared.openShortcutsApp()
            } label: {
                Text("Kurzbefehle öffnen")
                    .font(.system(size: 14, weight: .semibold, design: .rounded))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .background(Color.white.opacity(0.08), in: Capsule())
            }
            .buttonStyle(GlassPrimaryButtonStyle())
        }
    }

    private var dataSection: some View {
        CollapsibleSettingsSection(
            title: "Sichern",
            subtitle: "Backup",
            icon: "externaldrive.fill",
            storageKey: "timepay.konto.data"
        ) {
            Button { showBackup = true } label: {
                settingsNavRow(
                    icon: "arrow.triangle.2.circlepath",
                    title: "Backup",
                    subtitle: "Export oder Wiederherstellen"
                )
            }
            .buttonStyle(.plain)
            softDivider
            ipaExpiryRow
        }
    }

    private var ipaExpiryRow: some View {
        let status = IPAExpiryService.status()
        return HStack(alignment: .top, spacing: 12) {
            Image(systemName: "calendar.badge.clock")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(TimepayTheme.accentCyan)
                .frame(width: 22)
            VStack(alignment: .leading, spacing: 4) {
                if let status {
                    Text(status.line)
                        .font(.system(size: 15, weight: .semibold, design: .rounded))
                        .foregroundStyle(.white)
                    Text("\(status.sourceLabel) · \(status.expirationDate.formatted(date: .abbreviated, time: .omitted))")
                        .font(.system(size: 12, weight: .medium, design: .rounded))
                        .foregroundStyle(TimepayTheme.textSecondary)
                } else {
                    Text("IPA-Ablauf nicht lesbar")
                        .font(.system(size: 15, weight: .semibold, design: .rounded))
                        .foregroundStyle(.white)
                    Text("Kein Provisioning-Profil gefunden — Ablaufdatum wird nicht geschätzt.")
                        .font(.system(size: 12, weight: .medium, design: .rounded))
                        .foregroundStyle(TimepayTheme.textSecondary)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(.vertical, 4)
    }

    private var aboutSection: some View {
        CollapsibleSettingsSection(
            title: "Hilfe & Lernen",
            subtitle: "Einführungen",
            icon: "sparkles",
            storageKey: "timepay.konto.about"
        ) {
            storyRow(
                icon: "rectangle.stack.fill",
                title: "Alle Einführungen",
                subtitle: "Was · Wozu · Was kann alles"
            ) {
                showOnboardingHub = true
            }
            softDivider
            storyRow(
                icon: "sparkles",
                title: "Was ist TIMEPAY?",
                subtitle: OnboardingProgress.whatDone ? "Erneut ansehen" : "Grundidee"
            ) {
                showWhatOnboarding = true
            }
            softDivider
            storyRow(
                icon: "heart.text.square",
                title: "Wozu ist TIMEPAY?",
                subtitle: OnboardingProgress.whyDone ? "Erneut ansehen" : "Der Sinn dahinter"
            ) {
                showWhyOnboarding = true
            }
            softDivider
            storyRow(
                icon: "square.grid.2x2.fill",
                title: "Was kann TIMEPAY alles?",
                subtitle: OnboardingProgress.featuresDone ? "Erneut ansehen" : "Alle Funktionen"
            ) {
                showFeaturesOnboarding = true
            }
            softDivider
            storyRow(
                icon: "chart.line.uptrend.xyaxis",
                title: "Lebenszeit-Rechner",
                subtitle: "Stunden → Lebensjahre"
            ) {
                showWhyStory = true
            }
            softDivider
            storyRow(
                icon: "wave.3.right",
                title: "NFC & Zahlung im Detail",
                subtitle: "Lesegerät → Pay → Unlock"
            ) {
                showHowStory = true
            }
            softDivider
            storyRow(
                icon: "snowflake",
                title: "Warum Konto einfrieren?",
                subtitle: "Fokus, Lernen, Gespräche"
            ) {
                showFreezeStory = true
            }
            softDivider
            helpable("Beim App-Start die kurze „Was ist TIMEPAY?“-Story zeigen.") {
                Toggle(isOn: $showHowOnLaunch) {
                    Text("Einführung beim Start")
                        .foregroundStyle(.white)
                }
                .tint(TimepayTheme.accentCyan)
            }
        }
    }

    private var kontoOverviewStrip: some View {
        let s = PaymentService.shared.settings(in: modelContext)
        let bal = PaymentService.shared.balance(in: modelContext)
        let frozen = PaymentService.shared.isAccountFrozen(in: modelContext)
        return HStack(spacing: 10) {
            overviewChip(title: "Guthaben", value: "\(bal) Min")
            overviewChip(
                title: "Limit",
                value: "\(PaymentService.shared.dailyRemaining(in: modelContext)) übrig"
            )
            overviewChip(
                title: frozen ? "Freeze" : (s.isGlobalGuardActive ? "Schutz" : "Status"),
                value: frozen ? "aktiv" : (s.isGlobalGuardActive ? "an" : "bereit")
            )
        }
    }

    /// Sound / Haptik — Doppel-Scan und Volume-Fenster entfallen (fest: 2× Lauter in 2 s).
    @ViewBuilder
    private var payTechControls: some View {
        helpable("Sounds bei Zahlung.") {
            Toggle(isOn: $soundEnabled) {
                Text("Sounds").foregroundStyle(.white)
            }
            .tint(TimepayTheme.accentCyan)
        }
        if soundEnabled {
            softDivider
            helpable("Lautstärke der App-Sounds (unabhängig von der Hardware-Taste).") {
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text("Lautstärke")
                            .font(.system(size: 15, weight: .semibold, design: .rounded))
                            .foregroundStyle(.white)
                        Spacer(minLength: 8)
                        Text("\(Int((soundVolume * 100).rounded())) %")
                            .font(.system(size: 13, weight: .semibold, design: .rounded))
                            .foregroundStyle(TimepayTheme.accentCyan)
                            .monospacedDigit()
                    }
                    Slider(value: $soundVolume, in: 0...1)
                        .tint(TimepayTheme.accentCyan)
                }
            }
            softDivider
            helpable("Klang bei Erfolg — Vorschau testet Chime/Cash/Ping/Soft.") {
                soundPackPicker(title: "Bezahl-Sound", selection: $paySoundId, kind: .pay)
            }
            softDivider
            helpable("Klang bei Ablehnung.") {
                soundPackPicker(title: "Ablehn-Sound", selection: $declineSoundId, kind: .decline)
            }
        }
        softDivider
        helpable("Vibration: aus, wenig oder voll.") {
            VStack(alignment: .leading, spacing: 8) {
                Text("Haptik")
                    .font(.system(size: 15, weight: .semibold, design: .rounded))
                    .foregroundStyle(.white)
                Picker("Haptik", selection: $hapticProfile) {
                    Text("Aus").tag("off")
                    Text("Minimal").tag("minimal")
                    Text("Premium").tag("premium")
                }
                .pickerStyle(.segmented)
                .tint(TimepayTheme.accentCyan)
            }
        }
    }

    private func overviewChip(title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.system(size: 11, weight: .semibold, design: .rounded))
                .foregroundStyle(TimepayTheme.textSecondary)
            Text(value)
                .font(.system(size: 14, weight: .bold, design: .rounded))
                .foregroundStyle(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(
                    Capsule()
                        .fill(TimepayTheme.accentCyan.opacity(0.2))
                        .overlay(Capsule().strokeBorder(TimepayTheme.accentCyan.opacity(0.4), lineWidth: 1))
                )
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 12)
        .padding(.vertical, 12)
        .background(Color.white.opacity(0.06), in: Capsule())
    }

    private var questDayBlock: some View {
        let hour = PaymentService.shared.settings(in: modelContext).questDayResetHour
        return Button { showQuestDayReset = true } label: {
            settingsNavRow(
                icon: "moon.stars.fill",
                title: "Quest-Tageswechsel",
                subtitle: "Neuer Quest-Tag ab \(AppDayClock.hourLabel(hour))"
            )
        }
        .buttonStyle(.plain)
    }

    private var salaryBlock: some View {
        let s = salarySettingsPrepared
        let freq = SalaryFrequency(rawValue: s.salaryFrequency) ?? salaryFrequency
        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Gehalt")
                    .font(.system(size: 16, weight: .medium, design: .rounded))
                    .foregroundStyle(.white)
                Spacer()
                Text(salaryEnabled ? "\(salaryAmount) Min · \(salaryFrequency.title)" : "Aus")
                    .font(.system(size: 15, weight: .semibold, design: .rounded))
                    .foregroundStyle(.white)
            }
            if salaryEnabled {
                Text(SalaryService.scheduleSummary(frequency: freq, settings: s))
                    .font(.system(size: 12, weight: .medium, design: .rounded))
                    .foregroundStyle(TimepayTheme.accentCyan)
            }
            if let contractMsg = contractBadge(.salary) {
                Text(contractMsg)
                    .font(.system(size: 12, weight: .bold, design: .rounded))
                    .foregroundStyle(TimepayTheme.accentCyan)
            } else if let until = s.salaryUnlockDate {
                Text("Änderungsschutz aktiv")
                    .font(.system(size: 12, weight: .bold, design: .rounded))
                    .foregroundStyle(TimepayTheme.accentCyan)
                Text("Noch bis \(until.formatted(date: .abbreviated, time: .standard))")
                    .font(.system(size: 12, weight: .medium, design: .rounded))
                    .foregroundStyle(TimepayTheme.textSecondary)
            } else {
                Button("Gehalt ändern…") { showSalaryEditor = true }
                    .font(.system(size: 14, weight: .semibold, design: .rounded))
                    .foregroundStyle(TimepayTheme.accentCyan)
            }
            if salaryEnabled {
                Button { showSalaryAdvance = true } label: {
                    settingsNavRow(
                        icon: "bolt.fill",
                        title: "Gehalt vorziehen",
                        subtitle: salaryAdvanceSubtitle
                    )
                }
                .buttonStyle(.plain)
            }
            softDivider
            Button { showSalaryLockEditor = true } label: {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Gehalt-Änderungsschutz")
                            .font(.system(size: 15, weight: .semibold, design: .rounded))
                            .foregroundStyle(.white)
                        Text(PaymentService.lockLabel(s.salaryChangeLockSeconds))
                            .font(.system(size: 12, weight: .medium, design: .rounded))
                            .foregroundStyle(TimepayTheme.textSecondary)
                    }
                    Spacer()
                    Image(systemName: "chevron.right")
                        .foregroundStyle(.white.opacity(0.35))
                }
            }
            .buttonStyle(.plain)
        }
    }

    @ViewBuilder
    private var dailyLimitBlock: some View {
        let s = PaymentService.shared.settings(in: modelContext)
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Tageslimit")
                    .font(.system(size: 16, weight: .medium, design: .rounded))
                    .foregroundStyle(.white)
                Spacer()
                if s.dailyLimitSplitEnabled {
                    Text("Mo–Fr \(s.dailyLimitWeekdayMinutes) · Sa–So \(s.dailyLimitWeekendMinutes)")
                        .font(.system(size: 13, weight: .semibold, design: .rounded))
                        .foregroundStyle(.white)
                        .multilineTextAlignment(.trailing)
                } else {
                    Text("\(s.dailyLimitMinutes) Min")
                        .font(.system(size: 15, weight: .semibold, design: .rounded))
                        .foregroundStyle(.white)
                }
            }
            if s.dailyLimitSplitEnabled {
                Text("Heute: \(s.effectiveDailyLimit()) Min")
                    .font(.system(size: 12, weight: .medium, design: .rounded))
                    .foregroundStyle(TimepayTheme.accentCyan)
            }
            if let contractMsg = contractBadge(.dailyLimit) {
                Text(contractMsg)
                    .font(.system(size: 12, weight: .bold, design: .rounded))
                    .foregroundStyle(TimepayTheme.accentCyan)
                Text("Aktuelles Limit bleibt sichtbar — Änderung gesperrt.")
                    .font(.system(size: 12, weight: .regular, design: .rounded))
                    .foregroundStyle(TimepayTheme.textSecondary)
            } else if let until = s.dailyLimitUnlockDate {
                Text("Änderungsschutz aktiv")
                    .font(.system(size: 12, weight: .bold, design: .rounded))
                    .foregroundStyle(TimepayTheme.accentCyan)
                Text("Noch bis \(until.formatted(date: .abbreviated, time: .standard))")
                    .font(.system(size: 12, weight: .medium, design: .rounded))
                    .foregroundStyle(TimepayTheme.textSecondary)
                Text("Aktuelles Limit bleibt sichtbar — Änderung gesperrt.")
                    .font(.system(size: 12, weight: .regular, design: .rounded))
                    .foregroundStyle(TimepayTheme.textSecondary)
            } else {
                Button("Tageslimit ändern…") {
                    showLimitEditor = true
                }
                .font(.system(size: 14, weight: .semibold, design: .rounded))
                .foregroundStyle(TimepayTheme.accentCyan)
            }
            softDivider
            Button {
                showLockEditor = true
            } label: {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Änderungsschutz")
                            .font(.system(size: 15, weight: .semibold, design: .rounded))
                            .foregroundStyle(.white)
                        Text(PaymentService.lockLabel(s.limitChangeLockSeconds))
                            .font(.system(size: 12, weight: .medium, design: .rounded))
                            .foregroundStyle(TimepayTheme.textSecondary)
                    }
                    Spacer()
                    Image(systemName: "chevron.right")
                        .foregroundStyle(.white.opacity(0.35))
                }
            }
            .buttonStyle(.plain)
        }
    }

    private func settingsNavRow(icon: String, title: String, subtitle: String) -> some View {
        HStack(spacing: 14) {
            Image(systemName: icon)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(TimepayTheme.accentCyan)
                .frame(width: 34, height: 34)
                .background(Color.white.opacity(0.08), in: Circle())
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 15, weight: .semibold, design: .rounded))
                    .foregroundStyle(.white)
                Text(subtitle)
                    .font(.system(size: 12, weight: .medium, design: .rounded))
                    .foregroundStyle(TimepayTheme.textSecondary)
            }
            Spacer()
            Image(systemName: "chevron.right")
                .font(.system(size: 12, weight: .bold))
                .foregroundStyle(.white.opacity(0.35))
        }
        .contentShape(Rectangle())
    }

    private func storyRow(icon: String, title: String, subtitle: String, action: @escaping () -> Void) -> some View {
        Button {
            PaymentHaptics.light()
            action()
        } label: {
            HStack(spacing: 14) {
                Image(systemName: icon)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(TimepayTheme.accentCyan)
                    .frame(width: 36, height: 36)
                    .background(Color.white.opacity(0.08), in: Circle())
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.system(size: 15, weight: .semibold, design: .rounded))
                        .foregroundStyle(.white)
                    Text(subtitle)
                        .font(.system(size: 12, weight: .medium, design: .rounded))
                        .foregroundStyle(TimepayTheme.textSecondary)
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(.white.opacity(0.35))
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func shortcutField(title: String, text: Binding<String>, hint: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(title)
                    .font(.system(size: 15, weight: .semibold, design: .rounded))
                    .foregroundStyle(.white)
                Spacer()
                let resolved = PaymentService.resolveShortcutName(from: text.wrappedValue)
                Circle()
                    .fill(resolved.isEmpty ? TimepayTheme.danger.opacity(0.8) : TimepayTheme.success)
                    .frame(width: 8, height: 8)
            }
            HStack(spacing: 10) {
                Image(systemName: "link")
                    .foregroundStyle(TimepayTheme.accentCyan)
                TextField(hint, text: text)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .foregroundStyle(.white)
            }
            Button {
                let name = PaymentService.resolveShortcutName(from: text.wrappedValue)
                if name.isEmpty {
                    flash("Zuerst \(title)-Namen einfügen")
                } else {
                    PaymentService.shared.openUnlockShortcut(named: name)
                    flash("Test: \(name)")
                }
            } label: {
                Text("Testen")
                    .font(.system(size: 13, weight: .semibold, design: .rounded))
                    .foregroundStyle(TimepayTheme.accentCyan)
            }
            .buttonStyle(.plain)
        }
    }

    private var softDivider: some View {
        Divider().overlay(Color.white.opacity(0.08))
    }

    private func settingsCard<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        GlassCard(padding: 16, corner: 24) {
            VStack(alignment: .leading, spacing: 12) {
                content()
            }
        }
    }

    private func sectionLabel(_ title: String) -> some View {
        Text(title.uppercased())
            .font(.system(size: 11, weight: .bold, design: .rounded))
            .tracking(1.1)
            .foregroundStyle(TimepayTheme.textSecondary)
    }

    private func tipRow(icon: String, text: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(TimepayTheme.accentCyan)
                .frame(width: 22)
            Text(text)
                .font(.system(size: 14, weight: .medium, design: .rounded))
                .foregroundStyle(TimepayTheme.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    /// Setting row + separate help control (never long-presses the setting itself).
    @ViewBuilder
    private func helpable<Content: View>(_ text: String, @ViewBuilder content: () -> Content) -> some View {
        HStack(alignment: .center, spacing: 10) {
            content()
                .frame(maxWidth: .infinity, alignment: .leading)

            helpButton(text)
        }
    }

    private func helpButton(_ text: String) -> some View {
        Image(systemName: "questionmark.circle.fill")
            .font(.system(size: 22, weight: .semibold))
            .foregroundStyle(TimepayTheme.accentCyan.opacity(0.9))
            .frame(width: 44, height: 44)
            .contentShape(Rectangle())
            .accessibilityLabel("Hilfe")
            .accessibilityHint("Tippen für kurze Hilfe, halten für längere Anzeige")
            .onTapGesture {
                showHelpBanner(text, seconds: 2.8)
            }
            .onLongPressGesture(minimumDuration: 0.35, maximumDistance: 48) {
                showHelpBanner(text, seconds: 6.5)
            }
    }

    private enum SoundPackKind {
        case pay
        case decline
    }

    private func soundPackPicker(
        title: String,
        selection: Binding<String>,
        kind: SoundPackKind
    ) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.system(size: 15, weight: .semibold, design: .rounded))
                .foregroundStyle(.white)
            Group {
                switch kind {
                case .pay:
                    Picker(title, selection: selection) {
                        Text("Chime").tag("chime")
                        Text("Ping").tag("ping")
                        Text("Soft").tag("soft")
                        Text("Cash").tag("cash")
                    }
                case .decline:
                    Picker(title, selection: selection) {
                        Text("Reject").tag("reject")
                        Text("Thud").tag("thud")
                        Text("Buzz").tag("buzz")
                        Text("Stumm").tag("mute")
                    }
                }
            }
            .pickerStyle(.segmented)
            .tint(TimepayTheme.accentCyan)
            Button {
                switch kind {
                case .pay: previewPaySound()
                case .decline: previewDeclineSound()
                }
            } label: {
                Text("Vorschau")
                    .font(.system(size: 13, weight: .semibold, design: .rounded))
                    .foregroundStyle(TimepayTheme.accentCyan)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 7)
                    .background(Color.white.opacity(0.08), in: Capsule())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Vorschau \(title)")
        }
    }

    private func previewPaySound() {
        autosave()
        PaymentSoundPlayer.shared.playSuccess()
    }

    private func previewDeclineSound() {
        autosave()
        PaymentSoundPlayer.shared.playDecline()
    }

    private static func allowedPaySound(_ id: String) -> String {
        ["chime", "ping", "soft", "cash"].contains(id) ? id : "chime"
    }

    private static func allowedDeclineSound(_ id: String) -> String {
        ["reject", "thud", "buzz", "mute"].contains(id) ? id : "reject"
    }

    private static func allowedHaptic(_ id: String) -> String {
        ["off", "minimal", "premium"].contains(id) ? id : "premium"
    }

    private func showHelpBanner(_ text: String, seconds: Double) {
        PaymentHaptics.soft()
        helpText = text
        withAnimation(TimepayMotion.snappy) { helpVisible = true }
        // Bump token so overlapping timers don't hide a newer banner early.
        let token = UUID()
        helpBannerToken = token
        DispatchQueue.main.asyncAfter(deadline: .now() + seconds) {
            guard helpBannerToken == token else { return }
            withAnimation(TimepayMotion.soft) { helpVisible = false }
        }
    }

    private func load() {
        let s = PaymentService.shared.settings(in: modelContext)
        dailyLimit = s.dailyLimitMinutes
        defaultPay = s.defaultPayMinutes
        soundEnabled = s.soundEnabled
        soundVolume = min(1, max(0, s.soundVolume))
        paySoundId = Self.allowedPaySound(s.paySoundId)
        declineSoundId = Self.allowedDeclineSound(s.declineSoundId)
        hapticProfile = Self.allowedHaptic(s.hapticProfile)
        unlock1 = s.unlockShortcutName == "TIMEPAY-Unlock" ? "" : s.unlockShortcutName
        unlock5 = s.unlockShortcut5Min
        unlock10 = s.unlockShortcut10Min
        lockShortcut = s.lockShortcutName
        opensUnlockShortcut = s.opensUnlockShortcut
        postPayDestination = PostPayDestination(rawValue: s.postPayDestination) ?? .stay
        showHowOnLaunch = s.showHowStoryOnLaunch
        salaryEnabled = s.salaryEnabled
        salaryAmount = max(5, s.salaryAmountMinutes)
        salaryFrequency = SalaryFrequency(rawValue: s.salaryFrequency) ?? .weekly
        debounce = s.debounceSeconds
        volumeWindow = s.volumeDoubleWindow > 0 ? s.volumeDoubleWindow : 0.9
    }

    private func save() {
        let s = PaymentService.shared.settings(in: modelContext)
        let guardOn = s.isGlobalGuardActive
        // dailyLimit / salary only via protected APIs
        s.defaultPayMinutes = [1, 5, 10].contains(defaultPay) ? defaultPay : 1
        s.soundEnabled = soundEnabled
        s.soundVolume = min(1, max(0, soundVolume))
        s.paySoundId = Self.allowedPaySound(paySoundId)
        s.declineSoundId = Self.allowedDeclineSound(declineSoundId)
        s.hapticProfile = Self.allowedHaptic(hapticProfile)
        if !guardOn {
            s.unlockShortcutName = PaymentService.resolveShortcutName(from: unlock1)
            s.unlockShortcut5Min = PaymentService.resolveShortcutName(from: unlock5)
            s.unlockShortcut10Min = PaymentService.resolveShortcutName(from: unlock10)
            s.lockShortcutName = PaymentService.resolveShortcutName(from: lockShortcut)
            s.opensUnlockShortcut = opensUnlockShortcut
            s.debounceSeconds = 0
            s.volumeDoubleWindow = 2.0
            debounce = 0
            volumeWindow = 2.0
        }
        s.postPayDestination = postPayDestination.rawValue
        s.showHowStoryOnLaunch = showHowOnLaunch
        try? modelContext.save()
        PaymentSoundPlayer.syncFromSettings(s)
        PaymentHaptics.syncFromSettings(s)
        unlock1 = s.unlockShortcutName
        unlock5 = s.unlockShortcut5Min
        unlock10 = s.unlockShortcut10Min
        lockShortcut = s.lockShortcutName
        if guardOn {
            // Reload protected fields so UI doesn't look editable-saved.
            debounce = s.debounceSeconds
            volumeWindow = s.volumeDoubleWindow
            opensUnlockShortcut = s.opensUnlockShortcut
        }
    }

    private func autosave() { save() }

    private func flash(_ message: String) {
        toast = message
        withAnimation(.easeOut(duration: 0.2)) { toastVisible = true }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.8) {
            withAnimation(.easeIn(duration: 0.25)) { toastVisible = false }
        }
    }
}

// MARK: - Settings modifiers (split so the type-checker finishes)

private struct SettingsAutosaveModifier: ViewModifier {
    @Binding var soundEnabled: Bool
    @Binding var soundVolume: Double
    @Binding var paySoundId: String
    @Binding var declineSoundId: String
    @Binding var hapticProfile: String
    @Binding var debounce: Int
    @Binding var volumeWindow: Double
    @Binding var unlock1: String
    @Binding var unlock5: String
    @Binding var unlock10: String
    @Binding var lockShortcut: String
    @Binding var opensUnlockShortcut: Bool
    @Binding var postPayDestination: PostPayDestination
    @Binding var showHowOnLaunch: Bool
    @Binding var defaultPay: Int
    var onSave: () -> Void

    func body(content: Content) -> some View {
        content
            .onChange(of: soundEnabled) { _, _ in onSave() }
            .onChange(of: soundVolume) { _, _ in onSave() }
            .onChange(of: paySoundId) { _, _ in onSave() }
            .onChange(of: declineSoundId) { _, _ in onSave() }
            .onChange(of: hapticProfile) { _, _ in onSave() }
            .onChange(of: debounce) { _, _ in onSave() }
            .onChange(of: volumeWindow) { _, _ in onSave() }
            .onChange(of: unlock1) { _, _ in onSave() }
            .onChange(of: unlock5) { _, _ in onSave() }
            .onChange(of: unlock10) { _, _ in onSave() }
            .onChange(of: lockShortcut) { _, _ in onSave() }
            .onChange(of: opensUnlockShortcut) { _, _ in onSave() }
            .onChange(of: postPayDestination) { _, _ in onSave() }
            .onChange(of: showHowOnLaunch) { _, _ in onSave() }
            .onChange(of: defaultPay) { _, _ in onSave() }
    }
}

private struct SettingsStorySheetsModifier: ViewModifier {
    @Binding var showOnboardingHub: Bool
    @Binding var showWhatOnboarding: Bool
    @Binding var showWhyOnboarding: Bool
    @Binding var showFeaturesOnboarding: Bool
    @Binding var showWhyStory: Bool
    @Binding var showHowStory: Bool
    @Binding var showFreezeStory: Bool

    func body(content: Content) -> some View {
        content
            .sheet(isPresented: $showOnboardingHub) {
                OnboardingHubView().presentationDetents([.large])
            }
            .fullScreenCover(isPresented: $showWhatOnboarding) { OnboardingWhatIsView() }
            .fullScreenCover(isPresented: $showWhyOnboarding) { OnboardingWhyView() }
            .fullScreenCover(isPresented: $showFeaturesOnboarding) { OnboardingFeaturesView() }
            .fullScreenCover(isPresented: $showWhyStory) { WhyTimepayStoryView() }
            .fullScreenCover(isPresented: $showHowStory) { HowTimepayWorksStoryView() }
            .fullScreenCover(isPresented: $showFreezeStory) { AccountFreezeStoryView() }
    }
}

private struct SettingsWalletSheetsModifier: ViewModifier {
    var modelContext: ModelContext
    @Binding var showSavingsIntro: Bool
    @Binding var showSavings: Bool
    @Binding var showCredit: Bool
    @Binding var showBackup: Bool
    @Binding var showDonate: Bool
    @Binding var showPreBooking: Bool
    @Binding var showAutoSplit: Bool
    @Binding var showAutoDonate: Bool
    @Binding var showZeitvertrag: Bool
    @Binding var showLifeGarden: Bool
    @Binding var showSalaryAdvance: Bool
    var onSavingsOpened: () -> Void
    var onSavingsCancel: () -> Void

    func body(content: Content) -> some View {
        content
            .sheet(isPresented: $showSavingsIntro) {
                SavingsIntroView(onOpen: onSavingsOpened, onCancel: onSavingsCancel)
                    .presentationDetents([.medium])
            }
            .sheet(isPresented: $showSavings) {
                SavingsAccountView().presentationDetents([.large])
            }
            .sheet(isPresented: $showCredit) {
                CreditView().presentationDetents([.large])
            }
            .sheet(isPresented: $showBackup) {
                BackupSheet().presentationDetents([.large])
            }
            .sheet(isPresented: $showDonate) {
                NavigationStack {
                    DonateView()
                        .toolbar {
                            ToolbarItem(placement: .topBarTrailing) {
                                Button("Fertig") { showDonate = false }
                                    .foregroundStyle(TimepayTheme.accentCyan)
                            }
                        }
                }
                .presentationDetents([.large])
                .preferredColorScheme(.dark)
            }
            .sheet(isPresented: $showPreBooking) {
                PreBookingHubView().presentationDetents([.large])
            }
            .sheet(isPresented: $showAutoSplit) {
                AutoSplitSettingsView().presentationDetents([.large])
            }
            .sheet(isPresented: $showAutoDonate) {
                AutoDonateSettingsView().presentationDetents([.large])
            }
            .sheet(isPresented: $showZeitvertrag) {
                ZeitvertragHubView().presentationDetents([.large])
            }
            .sheet(isPresented: $showLifeGarden) {
                LifeGardenHubView().presentationDetents([.large])
            }
            .sheet(isPresented: $showSalaryAdvance) {
                SalaryAdvanceSheet().presentationDetents([.large])
            }
    }
}

private struct SettingsGuardSheetsModifier: ViewModifier {
    var modelContext: ModelContext
    @Binding var dailyLimit: Int
    @Binding var salaryEnabled: Bool
    @Binding var salaryAmount: Int
    @Binding var salaryFrequency: SalaryFrequency
    @Binding var showLimitEditor: Bool
    @Binding var showLockEditor: Bool
    @Binding var showSalaryEditor: Bool
    @Binding var showQuestDayReset: Bool
    @Binding var showSalaryLockEditor: Bool
    @Binding var showFreezeGate: Bool
    @Binding var showSchedule: Bool
    @Binding var showCooling: Bool
    @Binding var showCooldown: Bool
    @Binding var showGlobalGuard: Bool
    var flash: (String) -> Void

    func body(content: Content) -> some View {
        content
            .sheet(isPresented: $showLimitEditor) {
                let s = PaymentService.shared.settings(in: modelContext)
                DailyLimitEditSheet(
                    current: dailyLimit,
                    splitEnabled: s.dailyLimitSplitEnabled,
                    weekdayMinutes: s.dailyLimitWeekdayMinutes > 0 ? s.dailyLimitWeekdayMinutes : s.dailyLimitMinutes,
                    weekendMinutes: s.dailyLimitWeekendMinutes > 0 ? s.dailyLimitWeekendMinutes : max(s.dailyLimitMinutes, 240),
                    onSaveSingle: { newValue in
                        showLimitEditor = false
                        let result = PaymentService.shared.updateDailyLimit(newValue, in: modelContext)
                        if result.ok {
                            dailyLimit = PaymentService.shared.settings(in: modelContext).dailyLimitMinutes
                        }
                        flash(result.message)
                    },
                    onSaveSplit: { enabled, weekday, weekend in
                        showLimitEditor = false
                        let result = PaymentService.shared.updateDailyLimitSplit(
                            enabled: enabled,
                            weekdayMinutes: weekday,
                            weekendMinutes: weekend,
                            in: modelContext
                        )
                        if result.ok {
                            dailyLimit = PaymentService.shared.settings(in: modelContext).dailyLimitMinutes
                        }
                        flash(result.message)
                    },
                    onCancel: {
                        showLimitEditor = false
                    }
                )
                .presentationDetents([.medium, .large])
            }
            .sheet(isPresented: $showLockEditor) {
                LimitLockEditSheet(
                    currentSeconds: PaymentService.shared.settings(in: modelContext).limitChangeLockSeconds
                ) { seconds in
                    showLockEditor = false
                    flash(PaymentService.shared.updateLimitLockSeconds(seconds, in: modelContext).message)
                } onCancel: {
                    showLockEditor = false
                }
                .presentationDetents([.medium, .large])
            }
            .sheet(isPresented: $showSalaryEditor) {
                let s = PaymentService.shared.settings(in: modelContext)
                SalaryEditSheet(
                    enabled: salaryEnabled,
                    amount: salaryAmount,
                    frequency: salaryFrequency,
                    payHour: s.salaryPayHour,
                    weekday: s.salaryWeekday,
                    monthDay: s.salaryMonthDay
                ) { enabled, amount, freq, hour, weekday, monthDay in
                    showSalaryEditor = false
                    let result = PaymentService.shared.updateSalary(
                        enabled: enabled,
                        amountMinutes: amount,
                        frequency: freq.rawValue,
                        payHour: hour,
                        weekday: weekday,
                        monthDay: monthDay,
                        in: modelContext
                    )
                    if result.ok {
                        salaryEnabled = enabled
                        salaryAmount = amount
                        salaryFrequency = freq
                        SalaryService.rescheduleReminder(in: modelContext)
                    }
                    flash(result.message)
                } onCancel: {
                    showSalaryEditor = false
                }
                .presentationDetents([.large])
            }
            .sheet(isPresented: $showQuestDayReset) {
                QuestDayResetSheet(
                    currentHour: PaymentService.shared.settings(in: modelContext).questDayResetHour
                ) { hour in
                    showQuestDayReset = false
                    flash(PaymentService.shared.updateQuestDayResetHour(hour, in: modelContext).message)
                } onCancel: {
                    showQuestDayReset = false
                }
                .presentationDetents([.medium])
            }
            .sheet(isPresented: $showSalaryLockEditor) {
                LimitLockEditSheet(
                    currentSeconds: PaymentService.shared.settings(in: modelContext).salaryChangeLockSeconds
                ) { seconds in
                    showSalaryLockEditor = false
                    flash(PaymentService.shared.updateSalaryLockSeconds(seconds, in: modelContext).message)
                } onCancel: {
                    showSalaryLockEditor = false
                }
                .presentationDetents([.medium, .large])
            }
            .sheet(isPresented: $showFreezeGate) {
                AccountFreezeGateSheet { flash("Konto eingefroren") }
                    .presentationDetents([.large])
            }
            .sheet(isPresented: $showSchedule) {
                FreezeScheduleListView().presentationDetents([.large])
            }
            .sheet(isPresented: $showCooling) {
                CoolingPeriodSettingsView().presentationDetents([.large])
            }
            .sheet(isPresented: $showCooldown) {
                PaymentCooldownSettingsView().presentationDetents([.large])
            }
            .sheet(isPresented: $showGlobalGuard) {
                GlobalGuardSettingsView().presentationDetents([.large])
            }
    }
}
