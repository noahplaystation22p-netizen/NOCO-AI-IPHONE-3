import SwiftUI
import SwiftData

struct SettingsView: View {
    @Environment(\.modelContext) private var modelContext
    @State private var dailyLimit = 180
    @State private var defaultPay = 1
    @State private var soundEnabled = true
    @State private var unlock1 = ""
    @State private var unlock5 = ""
    @State private var unlock10 = ""
    @State private var lockShortcut = ""
    @State private var opensUnlockShortcut = true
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
    @State private var showDisableTopUp = false
    @State private var showFactoryReset = false
    @State private var appeared = false

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Konto")
                        .font(.system(size: 32, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                    Text("Kurzbefehle, Minuten & Sicherheit")
                        .font(.system(size: 14, weight: .medium, design: .rounded))
                        .foregroundStyle(TimepayTheme.textSecondary)
                }
                .padding(.top, 8)
                .opacity(appeared ? 1 : 0)
                .offset(y: appeared ? 0 : 10)

                settingsCard {
                    sectionLabel("Über TIMEPAY")
                    storyRow(
                        icon: "sparkles",
                        title: "Warum gibt es TIMEPAY?",
                        subtitle: "Lebenszeit sichtbar machen"
                    ) {
                        showWhyStory = true
                    }
                    softDivider
                    storyRow(
                        icon: "wave.3.right",
                        title: "Wie funktioniert TIMEPAY?",
                        subtitle: "NFC → Pay → Unlock"
                    ) {
                        showHowStory = true
                    }
                    softDivider
                    Toggle(isOn: $showHowOnLaunch) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Tutorial beim Start")
                                .foregroundStyle(.white)
                            Text("Kurzes How-to bei jedem App-Start.")
                                .font(.system(size: 12, weight: .regular, design: .rounded))
                                .foregroundStyle(TimepayTheme.textSecondary)
                        }
                    }
                    .tint(TimepayTheme.accentCyan)

                    DisclosureGroup {
                        VStack(alignment: .leading, spacing: 10) {
                            tipRow(icon: "1.circle.fill", text: "NFC-Automation: TIMEPAY-Intent + Unlock im selben Kurzbefehl.")
                            tipRow(icon: "2.circle.fill", text: "Unlock 1/5/10 und Sperr-Kurzbefehl für Storno eintragen.")
                            tipRow(icon: "3.circle.fill", text: "„Unlock aus TIMEPAY“ aus = kein zweites Shortcuts-Fenster.")
                        }
                        .padding(.top, 8)
                    } label: {
                        Text("Einrichtungstipps")
                            .font(.system(size: 13, weight: .semibold, design: .rounded))
                            .foregroundStyle(TimepayTheme.accentCyan)
                    }
                    .tint(TimepayTheme.accentCyan)
                    .padding(.top, 2)
                }
                .opacity(appeared ? 1 : 0)
                .offset(y: appeared ? 0 : 12)
                .animation(TimepayMotion.soft.delay(0.04), value: appeared)

                settingsCard {
                    sectionLabel("Kurzbefehle")
                    shortcutField(title: "1 Minute", text: $unlock1, hint: "Jomo Unlock 1 Min")
                    softDivider
                    shortcutField(title: "5 Minuten", text: $unlock5, hint: "Jomo Unlock 5 Min")
                    softDivider
                    shortcutField(title: "10 Minuten", text: $unlock10, hint: "Jomo Unlock 10 Min")
                    softDivider
                    shortcutField(title: "Sperren (Storno)", text: $lockShortcut, hint: "Jomo Lock / Blockieren")
                    Text("Sperre läuft bei Storno und springt per x-callback zurück.")
                        .font(.system(size: 12, weight: .regular, design: .rounded))
                        .foregroundStyle(TimepayTheme.textSecondary)
                    softDivider
                    Toggle(isOn: $opensUnlockShortcut) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Unlock aus TIMEPAY")
                                .foregroundStyle(.white)
                            Text("Aus = Unlock nur in deiner Automation.")
                                .font(.system(size: 12, weight: .regular, design: .rounded))
                                .foregroundStyle(TimepayTheme.textSecondary)
                        }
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
                    .padding(.top, 2)
                }
                .opacity(appeared ? 1 : 0)
                .offset(y: appeared ? 0 : 12)
                .animation(TimepayMotion.soft.delay(0.08), value: appeared)

                settingsCard {
                    sectionLabel("Minuten")
                    Toggle(isOn: $salaryEnabled) {
                        Text("Gehalt automatisch gutschreiben")
                            .foregroundStyle(.white)
                    }
                    .tint(TimepayTheme.accentCyan)
                    if salaryEnabled {
                        modernStepper(
                            title: "Betrag",
                            value: "\(salaryAmount) Min",
                            onMinus: { salaryAmount = max(5, salaryAmount - 5) },
                            onPlus: { salaryAmount = min(1000, salaryAmount + 5) }
                        )
                        Picker("Rhythmus", selection: $salaryFrequency) {
                            ForEach(SalaryFrequency.allCases) { f in
                                Text(f.title).tag(f)
                            }
                        }
                        .pickerStyle(.segmented)
                    }
                    softDivider
                    modernStepper(
                        title: "Tageslimit",
                        value: "\(dailyLimit) Min",
                        onMinus: { dailyLimit = max(10, dailyLimit - 10) },
                        onPlus: { dailyLimit = min(600, dailyLimit + 10) }
                    )
                }
                .opacity(appeared ? 1 : 0)
                .offset(y: appeared ? 0 : 12)
                .animation(TimepayMotion.soft.delay(0.12), value: appeared)

                settingsCard {
                    sectionLabel("Aufstocken")
                    let locked = PaymentService.shared.isTopUpLocked(in: modelContext)
                    let s = PaymentService.shared.settings(in: modelContext)
                    if locked {
                        Text("Gesperrt")
                            .font(.system(size: 15, weight: .bold, design: .rounded))
                            .foregroundStyle(TimepayTheme.danger)
                        if let until = s.topUpUnlockDate {
                            Text("Wieder ab \(until.formatted(date: .abbreviated, time: .shortened))")
                                .font(.system(size: 13, weight: .medium, design: .rounded))
                                .foregroundStyle(TimepayTheme.textSecondary)
                        }
                        Button {
                            showFactoryReset = true
                        } label: {
                            Text("App zurücksetzen")
                                .font(.system(size: 14, weight: .semibold, design: .rounded))
                                .foregroundStyle(.white)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 12)
                                .background(TimepayTheme.danger.opacity(0.85), in: Capsule())
                        }
                        .buttonStyle(GlassPrimaryButtonStyle())
                    } else {
                        Text("Nur Gehalt — keine Extra-Minuten mehr.")
                            .font(.system(size: 13, weight: .medium, design: .rounded))
                            .foregroundStyle(TimepayTheme.textSecondary)
                        Button {
                            showDisableTopUp = true
                        } label: {
                            Text("Aufstocken sperren…")
                                .font(.system(size: 14, weight: .semibold, design: .rounded))
                                .foregroundStyle(.white)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 12)
                                .background(Color.white.opacity(0.1), in: Capsule())
                        }
                        .buttonStyle(GlassPrimaryButtonStyle())

                        if s.topUpDisabled,
                           s.topUpLockedUntil > 0,
                           Date().timeIntervalSince1970 >= s.topUpLockedUntil {
                            Button {
                                if PaymentService.shared.enableTopUpIfAllowed(in: modelContext) {
                                    flash("Aufstocken wieder aktiv")
                                }
                            } label: {
                                Text("Wieder aktivieren")
                                    .font(.system(size: 13, weight: .semibold, design: .rounded))
                                    .foregroundStyle(TimepayTheme.accentCyan)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .opacity(appeared ? 1 : 0)
                .offset(y: appeared ? 0 : 12)
                .animation(TimepayMotion.soft.delay(0.16), value: appeared)

                settingsCard {
                    sectionLabel("Sicherheit")
                    modernStepper(
                        title: "Doppel-Scan-Schutz",
                        value: "\(debounce) s",
                        onMinus: { debounce = max(1, debounce - 1) },
                        onPlus: { debounce = min(30, debounce + 1) }
                    )
                    softDivider
                    modernStepper(
                        title: "Volume-Fenster",
                        value: String(format: "%.1fs", volumeWindow),
                        onMinus: { volumeWindow = max(0.5, (volumeWindow * 10 - 1).rounded() / 10) },
                        onPlus: { volumeWindow = min(1.4, (volumeWindow * 10 + 1).rounded() / 10) }
                    )
                    softDivider
                    Toggle(isOn: $soundEnabled) {
                        Text("Sounds")
                            .foregroundStyle(.white)
                    }
                    .tint(TimepayTheme.accentCyan)
                }
                .opacity(appeared ? 1 : 0)
                .offset(y: appeared ? 0 : 12)
                .animation(TimepayMotion.soft.delay(0.2), value: appeared)

                if toastVisible {
                    Text(toast)
                        .font(.system(size: 13, weight: .semibold, design: .rounded))
                        .foregroundStyle(TimepayTheme.success)
                        .frame(maxWidth: .infinity)
                        .transition(.opacity.combined(with: .move(edge: .bottom)))
                }
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 88)
        }
        .onAppear {
            load()
            appeared = false
            withAnimation(TimepayMotion.soft) { appeared = true }
        }
        .onChange(of: soundEnabled) { _, _ in autosave() }
        .onChange(of: dailyLimit) { _, _ in autosave() }
        .onChange(of: debounce) { _, _ in autosave() }
        .onChange(of: volumeWindow) { _, _ in autosave() }
        .onChange(of: unlock1) { _, _ in autosave() }
        .onChange(of: unlock5) { _, _ in autosave() }
        .onChange(of: unlock10) { _, _ in autosave() }
        .onChange(of: lockShortcut) { _, _ in autosave() }
        .onChange(of: opensUnlockShortcut) { _, _ in autosave() }
        .onChange(of: showHowOnLaunch) { _, _ in autosave() }
        .onChange(of: salaryEnabled) { _, _ in autosave() }
        .onChange(of: salaryAmount) { _, _ in autosave() }
        .onChange(of: salaryFrequency) { _, _ in autosave() }
        .fullScreenCover(isPresented: $showWhyStory) {
            WhyTimepayStoryView()
        }
        .fullScreenCover(isPresented: $showHowStory) {
            HowTimepayWorksStoryView()
        }
        .sheet(isPresented: $showDisableTopUp) {
            DisableTopUpSheet { ok in
                showDisableTopUp = false
                if ok { flash("Aufstocken gesperrt") }
            }
            .presentationDetents([.large])
        }
        .sheet(isPresented: $showFactoryReset) {
            FactoryResetSheet { ok in
                showFactoryReset = false
                if ok { flash("Sperre aufgehoben") }
            }
            .presentationDetents([.medium])
        }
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

    private func modernStepper(title: String, value: String, onMinus: @escaping () -> Void, onPlus: @escaping () -> Void) -> some View {
        HStack {
            Text(title)
                .font(.system(size: 16, weight: .medium, design: .rounded))
                .foregroundStyle(.white)
            Spacer()
            HStack(spacing: 14) {
                circleButton("minus", action: onMinus)
                Text(value)
                    .font(.system(size: 15, weight: .semibold, design: .rounded))
                    .foregroundStyle(.white)
                    .frame(minWidth: 64)
                circleButton("plus", action: onPlus)
            }
        }
    }

    private func circleButton(_ system: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: system)
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(.white)
                .frame(width: 32, height: 32)
                .background(Color.white.opacity(0.1), in: Circle())
        }
        .buttonStyle(.plain)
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

    private func load() {
        let s = PaymentService.shared.settings(in: modelContext)
        dailyLimit = s.dailyLimitMinutes
        defaultPay = s.defaultPayMinutes
        soundEnabled = s.soundEnabled
        unlock1 = s.unlockShortcutName == "TIMEPAY-Unlock" ? "" : s.unlockShortcutName
        unlock5 = s.unlockShortcut5Min
        unlock10 = s.unlockShortcut10Min
        lockShortcut = s.lockShortcutName
        opensUnlockShortcut = s.opensUnlockShortcut
        showHowOnLaunch = s.showHowStoryOnLaunch
        salaryEnabled = s.salaryEnabled
        salaryAmount = max(5, s.salaryAmountMinutes)
        salaryFrequency = SalaryFrequency(rawValue: s.salaryFrequency) ?? .weekly
        debounce = s.debounceSeconds
        volumeWindow = s.volumeDoubleWindow > 0 ? s.volumeDoubleWindow : 0.9
    }

    private func save() {
        let s = PaymentService.shared.settings(in: modelContext)
        s.dailyLimitMinutes = dailyLimit
        s.defaultPayMinutes = defaultPay
        s.soundEnabled = soundEnabled
        s.unlockShortcutName = PaymentService.resolveShortcutName(from: unlock1)
        s.unlockShortcut5Min = PaymentService.resolveShortcutName(from: unlock5)
        s.unlockShortcut10Min = PaymentService.resolveShortcutName(from: unlock10)
        s.lockShortcutName = PaymentService.resolveShortcutName(from: lockShortcut)
        s.opensUnlockShortcut = opensUnlockShortcut
        s.showHowStoryOnLaunch = showHowOnLaunch
        s.salaryEnabled = salaryEnabled
        s.salaryAmountMinutes = salaryAmount
        s.salaryFrequency = salaryFrequency.rawValue
        s.debounceSeconds = debounce
        s.volumeDoubleWindow = volumeWindow
        try? modelContext.save()
        unlock1 = s.unlockShortcutName
        unlock5 = s.unlockShortcut5Min
        unlock10 = s.unlockShortcut10Min
        lockShortcut = s.lockShortcutName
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
