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

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 14) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Konto")
                        .font(.system(size: 32, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                    Text("? tippen = Hilfe · ? halten = Hilfe länger")
                        .font(.system(size: 13, weight: .medium, design: .rounded))
                        .foregroundStyle(TimepayTheme.textSecondary)
                }
                .padding(.top, 8)

                kontoOverviewStrip

                CollapsibleSettingsSection(
                    title: "Sicherheit",
                    subtitle: "Globaler Änderungsschutz",
                    icon: "lock.shield.fill",
                    storageKey: "timepay.konto.sec",
                    defaultExpanded: true
                ) {
                    helpable("Sperrt Auszahlungsregeln für eine gewählte Dauer — auch vor impulsiven Änderungen.") {
                        Button { showGlobalGuard = true } label: {
                            settingsNavRow(
                                icon: PaymentService.shared.settings(in: modelContext).isGlobalGuardActive
                                    ? "lock.shield.fill" : "lock.shield",
                                title: "Änderungsschutz (global)",
                                subtitle: PaymentService.shared.settings(in: modelContext).isGlobalGuardActive
                                    ? "Aktiv — Einstellungen gesperrt"
                                    : "Alle Auszahlungsregeln schützen"
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }

                CollapsibleSettingsSection(
                    title: "Wallet",
                    subtitle: "Pay, Sparkonto, Kredit, Spenden, Winter",
                    icon: "creditcard.fill",
                    storageKey: "timepay.konto.wallet",
                    defaultExpanded: true
                ) {
                    helpable("Startbetrag für den Pay-Tab: 1, 5 oder 10 Minuten.") {
                        Picker("Pay-Standard", selection: $defaultPay) {
                            Text("1 Min").tag(1)
                            Text("5 Min").tag(5)
                            Text("10 Min").tag(10)
                        }
                        .pickerStyle(.segmented)
                    }
                    softDivider
                    helpable("Zeit im Voraus buchen und Minuten sparen.") {
                        Button { showPreBooking = true } label: {
                            settingsNavRow(
                                icon: "calendar.badge.plus",
                                title: "TIMEPAY PRE-BOOKING",
                                subtitle: "Vorausplanen · \(PreBookingPricing.discountPercent) % Rabatt"
                            )
                        }
                        .buttonStyle(.plain)
                    }
                    softDivider
                    helpable("Minuten zurücklegen — Auszahlen nur mit Face ID.") {
                        Group {
                            if PaymentService.shared.isSavingsOpen(in: modelContext) {
                                Button { showSavings = true } label: {
                                    settingsNavRow(
                                        icon: "lock.rectangle.stack.fill",
                                        title: "Sparkonto",
                                        subtitle: "\(PaymentService.shared.savingsBalance(in: modelContext)) Min gespart"
                                    )
                                }
                                .buttonStyle(.plain)
                            } else {
                                Button { showSavingsIntro = true } label: {
                                    settingsNavRow(
                                        icon: "lock.rectangle.stack.fill",
                                        title: "Sparkonto eröffnen",
                                        subtitle: "Geschützter Tresor für Minuten"
                                    )
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                    softDivider
                    helpable("Minuten endgültig abgeben — symbolisch, kein echtes Geld.") {
                        Button { showDonate = true } label: {
                            settingsNavRow(
                                icon: "heart.fill",
                                title: "Spenden",
                                subtitle: "Bildschirmzeit bewusst verschenken"
                            )
                        }
                        .buttonStyle(.plain)
                    }
                    softDivider
                    helpable("Bei 0 Min ausleihen — nur wenn kreditwürdig. Rückzahlung mind. 2×.") {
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
                    helpable("Wohin nach erfolgreicher Zahlung: in TIMEPAY bleiben oder App verlassen.") {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("Nach dem Bezahlen")
                                .font(.system(size: 15, weight: .semibold, design: .rounded))
                                .foregroundStyle(.white)
                            Picker("Ziel", selection: $postPayDestination) {
                                ForEach(PostPayDestination.allCases) { dest in
                                    Text(dest.title).tag(dest)
                                }
                            }
                            .pickerStyle(.menu)
                            .tint(TimepayTheme.accentCyan)
                            Text(postPayDestination.subtitle)
                                .font(.system(size: 12, weight: .medium, design: .rounded))
                                .foregroundStyle(TimepayTheme.textSecondary)
                        }
                    }
                    if PaymentService.shared.settings(in: modelContext).winterThemeOwned
                        || PaymentService.shared.fetchWalletOwnsWinter(in: modelContext) {
                        softDivider
                        Toggle(isOn: Binding(
                            get: { PaymentService.shared.settings(in: modelContext).winterThemeEnabled },
                            set: { WinterThemeStore.setEnabled($0, in: modelContext) }
                        )) {
                            Text("Winter Theme")
                                .foregroundStyle(.white)
                        }
                        .tint(TimepayTheme.accentCyan)
                    }
                }

                CollapsibleSettingsSection(
                    title: "Einnahmen & Limit",
                    subtitle: "Gehalt, Quest-Tag, Tageslimit",
                    icon: "chart.line.uptrend.xyaxis",
                    storageKey: "timepay.konto.income"
                ) {
                    helpable("Automatische Minuten-Gutschrift zu deiner gewählten Uhrzeit.") {
                        salaryBlock
                    }
                    softDivider
                    helpable("Ab welcher Uhrzeit Quests als neuer Tag zählen.") {
                        questDayBlock
                    }
                    softDivider
                    helpable("Maximale Minuten, die du pro Tag ausgeben darfst.") {
                        dailyLimitBlock
                    }
                    softDivider
                    helpable("Flammen-Streak: alle Pflicht-Quests + Limit → +1…10 Min am Stück.") {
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
                                Text({
                                    let s = PaymentService.shared.settings(in: modelContext)
                                    return s.streakCount > 0 ? "Aktuell \(s.streakCount) Tage" : "Ansporn für volle Quest-Tage"
                                }())
                                    .font(.system(size: 12, weight: .medium, design: .rounded))
                                    .foregroundStyle(TimepayTheme.textSecondary)
                            }
                        }
                        .tint(TimepayTheme.accentCyan)
                    }
                }

                CollapsibleSettingsSection(
                    title: "Auszahlungssperren",
                    subtitle: "Freeze, Zeitplan, Cooling, Cooldown",
                    icon: "hand.raised.fill",
                    storageKey: "timepay.konto.payout"
                ) {
                    helpable("Friert Auszahlungen ein — nicht abbrechbar, danach kleiner Bonus.") {
                        Button { showFreezeGate = true } label: {
                            settingsNavRow(
                                icon: "snowflake",
                                title: "Konto einfrieren",
                                subtitle: PaymentService.shared.isAccountFrozen(in: modelContext)
                                    ? "Aktiv — Countdown läuft"
                                    : "Pay & Unlock bewusst sperren"
                            )
                        }
                        .buttonStyle(.plain)
                        .disabled(PaymentService.shared.isAccountFrozen(in: modelContext))
                    }
                    softDivider
                    helpable("Wiederkehrende Zeiten ohne Auszahlung (z. B. Schule).") {
                        Button { showSchedule = true } label: {
                            settingsNavRow(
                                icon: "calendar.badge.clock",
                                title: "Zeitplan",
                                subtitle: FreezeScheduleEngine.activeSchedule(in: modelContext).map { "Jetzt: \($0.title)" }
                                    ?? "Automatische Sperrzeiten"
                            )
                        }
                        .buttonStyle(.plain)
                    }
                    softDivider
                    helpable("Bedenkzeit vor der Zahlung — danach tippst du auf „Jetzt bezahlen“.") {
                        Button { showCooling = true } label: {
                            settingsNavRow(
                                icon: "hourglass",
                                title: "Cooling Period",
                                subtitle: "Wartezeit vor dem Bezahlen"
                            )
                        }
                        .buttonStyle(.plain)
                    }
                    softDivider
                    helpable("Kurze Pause nach erfolgreicher Zahlung — verhindert Ketten-Pays.") {
                        Button { showCooldown = true } label: {
                            settingsNavRow(
                                icon: "timer",
                                title: "Payment Cooldown",
                                subtitle: PaymentService.lockLabel(
                                    PaymentService.shared.settings(in: modelContext).paymentCooldownSeconds
                                )
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }

                CollapsibleSettingsSection(
                    title: "Zahlungstechnik",
                    subtitle: "Debounce, Sounds, Haptik",
                    icon: "slider.horizontal.3",
                    storageKey: "timepay.konto.paytech"
                ) {
                    helpable("Gleiche NFC-/URL-Zahlung nur einmal in dieser Zeit — nicht Face ID.") {
                        TimeWheels.IntWheel(title: "Doppel-Scan-Schutz", value: $debounce, range: 1...30, unit: "s")
                    }
                    softDivider
                    helpable("Zeitfenster für doppeltes Lauter/Leiser bei der Zahlung.") {
                        Picker("Volume-Fenster", selection: $volumeWindow) {
                            ForEach([0.5, 0.7, 0.9, 1.1, 1.4], id: \.self) { v in
                                Text(String(format: "%.1f s", v)).tag(v)
                            }
                        }
                        .pickerStyle(.wheel)
                        .frame(height: 100)
                    }
                    softDivider
                    helpable("Zahlungs-Sounds ein oder aus.") {
                        Toggle(isOn: $soundEnabled) {
                            Text("Sounds").foregroundStyle(.white)
                        }
                        .tint(TimepayTheme.accentCyan)
                    }
                    if soundEnabled {
                        softDivider
                        helpable("Lautstärke der Zahlungs-Sounds.") {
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
                        helpable("Klang bei erfolgreicher Zahlung.") {
                            soundPackPicker(
                                title: "Bezahl-Sound",
                                selection: $paySoundId,
                                options: [
                                    SoundPackOption(id: "chime", label: "Chime"),
                                    SoundPackOption(id: "ping", label: "Ping"),
                                    SoundPackOption(id: "soft", label: "Soft"),
                                    SoundPackOption(id: "cash", label: "Cash")
                                ],
                                preview: { previewPaySound() }
                            )
                        }
                        softDivider
                        helpable("Klang bei Ablehnung. Stumm spielt nichts.") {
                            soundPackPicker(
                                title: "Ablehn-Sound",
                                selection: $declineSoundId,
                                options: [
                                    SoundPackOption(id: "reject", label: "Reject"),
                                    SoundPackOption(id: "thud", label: "Thud"),
                                    SoundPackOption(id: "buzz", label: "Buzz"),
                                    SoundPackOption(id: "mute", label: "Stumm")
                                ],
                                preview: { previewDeclineSound() }
                            )
                        }
                    }
                    softDivider
                    helpable("Vibration bei Tippen und Zahlung: aus, reduziert oder voll.") {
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

                CollapsibleSettingsSection(
                    title: "Kurzbefehle",
                    subtitle: "Unlock & Sperren einrichten",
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

                CollapsibleSettingsSection(
                    title: "Daten",
                    subtitle: "Sicherung des Kontos",
                    icon: "externaldrive.fill",
                    storageKey: "timepay.konto.data"
                ) {
                    Button { showBackup = true } label: {
                        settingsNavRow(
                            icon: "arrow.triangle.2.circlepath",
                            title: "Backup & Wiederherstellen",
                            subtitle: "Exportieren oder einspielen"
                        )
                    }
                    .buttonStyle(.plain)
                }

                CollapsibleSettingsSection(
                    title: "TIMEPAY kennenlernen",
                    subtitle: "Einführungen & Tutorial",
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
            .overlay(alignment: .top) {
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
        .onAppear { load() }
        .onChange(of: soundEnabled) { _, _ in autosave() }
        .onChange(of: soundVolume) { _, _ in autosave() }
        .onChange(of: paySoundId) { _, _ in autosave() }
        .onChange(of: declineSoundId) { _, _ in autosave() }
        .onChange(of: hapticProfile) { _, _ in autosave() }
        .onChange(of: debounce) { _, _ in autosave() }
        .onChange(of: volumeWindow) { _, _ in autosave() }
        .onChange(of: unlock1) { _, _ in autosave() }
        .onChange(of: unlock5) { _, _ in autosave() }
        .onChange(of: unlock10) { _, _ in autosave() }
        .onChange(of: lockShortcut) { _, _ in autosave() }
        .onChange(of: opensUnlockShortcut) { _, _ in autosave() }
        .onChange(of: postPayDestination) { _, _ in autosave() }
        .onChange(of: showHowOnLaunch) { _, _ in autosave() }
        .sheet(isPresented: $showOnboardingHub) {
            OnboardingHubView()
                .presentationDetents([.large])
        }
        .fullScreenCover(isPresented: $showWhatOnboarding) {
            OnboardingWhatIsView()
        }
        .fullScreenCover(isPresented: $showWhyOnboarding) {
            OnboardingWhyView()
        }
        .fullScreenCover(isPresented: $showFeaturesOnboarding) {
            OnboardingFeaturesView()
        }
        .fullScreenCover(isPresented: $showWhyStory) {
            WhyTimepayStoryView()
        }
        .fullScreenCover(isPresented: $showHowStory) {
            HowTimepayWorksStoryView()
        }
        .fullScreenCover(isPresented: $showFreezeStory) {
            AccountFreezeStoryView()
        }
        .sheet(isPresented: $showSavingsIntro) {
            SavingsIntroView {
                _ = PaymentService.shared.openSavingsAccount(in: modelContext)
                showSavingsIntro = false
                showSavings = true
                flash("Sparkonto eröffnet")
            } onCancel: {
                showSavingsIntro = false
            }
            .presentationDetents([.medium])
        }
        .sheet(isPresented: $showSavings) {
            SavingsAccountView()
                .presentationDetents([.large])
        }
        .sheet(isPresented: $showCredit) {
            CreditView()
                .presentationDetents([.large])
        }
        .sheet(isPresented: $showBackup) {
            BackupSheet()
                .presentationDetents([.large])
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
        .onChange(of: defaultPay) { _, _ in autosave() }
        .sheet(isPresented: $showLimitEditor) {
            DailyLimitEditSheet(current: dailyLimit) { newValue in
                showLimitEditor = false
                let result = PaymentService.shared.updateDailyLimit(newValue, in: modelContext)
                if result.ok {
                    dailyLimit = PaymentService.shared.settings(in: modelContext).dailyLimitMinutes
                    flash(result.message)
                } else {
                    flash(result.message)
                }
            } onCancel: {
                showLimitEditor = false
            }
            .presentationDetents([.medium, .large])
        }
        .sheet(isPresented: $showLockEditor) {
            LimitLockEditSheet(
                currentSeconds: PaymentService.shared.settings(in: modelContext).limitChangeLockSeconds
            ) { seconds in
                showLockEditor = false
                let result = PaymentService.shared.updateLimitLockSeconds(seconds, in: modelContext)
                flash(result.message)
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
                let result = PaymentService.shared.updateQuestDayResetHour(hour, in: modelContext)
                flash(result.message)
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
                let result = PaymentService.shared.updateSalaryLockSeconds(seconds, in: modelContext)
                flash(result.message)
            } onCancel: {
                showSalaryLockEditor = false
            }
            .presentationDetents([.medium, .large])
        }
        .sheet(isPresented: $showFreezeGate) {
            AccountFreezeGateSheet {
                flash("Konto eingefroren")
            }
            .presentationDetents([.large])
        }
        .sheet(isPresented: $showSchedule) {
            FreezeScheduleListView()
                .presentationDetents([.large])
        }
        .sheet(isPresented: $showCooling) {
            CoolingPeriodSettingsView()
                .presentationDetents([.large])
        }
        .sheet(isPresented: $showCooldown) {
            PaymentCooldownSettingsView()
                .presentationDetents([.medium, .large])
        }
        .sheet(isPresented: $showGlobalGuard) {
            GlobalGuardSettingsView()
                .presentationDetents([.large])
        }
        .sheet(isPresented: $showPreBooking) {
            PreBookingHubView()
                .presentationDetents([.large])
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
        return CreditService.assessment(in: modelContext).tier.title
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
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 12)
        .padding(.vertical, 12)
        .background(Color.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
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
            if let until = s.salaryUnlockDate {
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
                Text("\(s.dailyLimitMinutes) Min")
                    .font(.system(size: 15, weight: .semibold, design: .rounded))
                    .foregroundStyle(.white)
            }
            if let until = s.dailyLimitUnlockDate {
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

    private struct SoundPackOption: Identifiable {
        let id: String
        let label: String
    }

    private func soundPackPicker(
        title: String,
        selection: Binding<String>,
        options: [SoundPackOption],
        preview: @escaping () -> Void
    ) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.system(size: 15, weight: .semibold, design: .rounded))
                .foregroundStyle(.white)
            Picker(title, selection: selection) {
                ForEach(options) { option in
                    Text(option.label).tag(option.id)
                }
            }
            .pickerStyle(.segmented)
            .tint(TimepayTheme.accentCyan)
            Button(action: preview) {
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
            s.debounceSeconds = debounce
            s.volumeDoubleWindow = volumeWindow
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
