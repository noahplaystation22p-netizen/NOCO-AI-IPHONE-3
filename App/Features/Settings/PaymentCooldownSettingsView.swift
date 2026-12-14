import SwiftUI
import SwiftData

struct PaymentCooldownSettingsView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    @State private var preset: CoolingWaitPreset = .none
    @State private var customSeconds = 120
    @State private var adaptiveOn = false
    @State private var windowPreset: CoolingWaitPreset = .m5
    @State private var windowCustom = 300
    @State private var steps: [Int] = AdaptivePayLock.parseSteps(AdaptivePayLock.defaultStepsCSV)
    @State private var toast = ""
    @State private var tick = Date()

    private var settings: AppSettings {
        PaymentService.shared.settings(in: modelContext)
    }

    private var lockCheck: (ok: Bool, message: String) {
        let guardCheck = PaymentAuthorization.assertSettingsEditable(in: modelContext)
        if !guardCheck.ok { return guardCheck }
        if let msg = ZeitvertragService.isSettingLocked(.paymentCooldown, in: modelContext) {
            return (false, msg)
        }
        if let msg = ZeitvertragService.isSettingLocked(.adaptiveLock, in: modelContext) {
            return (false, msg)
        }
        return (true, "")
    }

    private var locked: Bool { !lockCheck.ok }

    private var selectedFixedSeconds: Int {
        preset == .custom ? max(0, customSeconds) : max(0, preset.seconds)
    }

    private var selectedWindowSeconds: Int {
        AdaptivePayLock.clampWindow(
            windowPreset == .custom ? max(60, windowCustom) : max(60, windowPreset.seconds == 0 ? 60 : windowPreset.seconds)
        )
    }

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 20) {
                    intro
                    liveStatusCard
                    fixedSection
                    adaptiveSection
                    if locked {
                        Text(lockCheck.message)
                            .font(.system(size: 13, weight: .semibold, design: .rounded))
                            .foregroundStyle(TimepayTheme.accentCyan)
                    }
                    saveButton
                    if !toast.isEmpty {
                        Text(toast)
                            .font(.system(size: 13, weight: .semibold, design: .rounded))
                            .foregroundStyle(TimepayTheme.success)
                    }
                }
                .padding(22)
                .padding(.bottom, 28)
            }
            .background(TimepayTheme.backgroundTop.ignoresSafeArea())
            .navigationTitle("Zahlungssperren")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Fertig") { dismiss() }
                        .foregroundStyle(TimepayTheme.accentCyan)
                }
            }
            .onAppear(perform: load)
            .onReceive(Timer.publish(every: 1, on: .main, in: .common).autoconnect()) { date in
                tick = date
                _ = settings.clearPaymentCooldownIfExpired()
                _ = AdaptivePayLock.clearExpired(settings: settings)
            }
        }
        .preferredColorScheme(.dark)
    }

    private var intro: some View {
                    Text("Nach dem Bezahlen kurz warten — fest oder steigend, je öfter du zahlst. Gilt überall (App, NFC, Kurzbefehl).")
                        .font(.system(size: 13, weight: .medium, design: .rounded))
                        .foregroundStyle(TimepayTheme.textSecondary)
    }

    private var liveStatusCard: some View {
        let _ = tick
        let adaptive = AdaptivePayLock.status(settings: settings)
        return GlassCard(padding: 14, corner: 18) {
            VStack(alignment: .leading, spacing: 8) {
                Text("JETZT")
                    .font(.system(size: 11, weight: .bold, design: .rounded))
                    .tracking(1.0)
                    .foregroundStyle(TimepayTheme.textSecondary)
                if let until = settings.effectivePayLockEndDate {
                    let remaining = max(0, Int(ceil(until.timeIntervalSinceNow)))
                    Text("Gesperrt noch \(PaymentService.lockLabel(remaining))")
                        .font(.system(size: 16, weight: .bold, design: .rounded))
                        .foregroundStyle(Color.orange)
                    Text("bis \(until.formatted(date: .omitted, time: .shortened))")
                        .font(.system(size: 12, weight: .medium, design: .rounded))
                        .foregroundStyle(TimepayTheme.textSecondary)
                } else {
                    Text("Keine aktive Sperre")
                        .font(.system(size: 16, weight: .bold, design: .rounded))
                        .foregroundStyle(TimepayTheme.success)
                }
                if adaptive.enabled {
                    Text(adaptive.message)
                        .font(.system(size: 12, weight: .medium, design: .rounded))
                        .foregroundStyle(TimepayTheme.textSecondary)
                }
            }
        }
    }

    private var fixedSection: some View {
        GlassCard(padding: 16, corner: 20) {
            VStack(alignment: .leading, spacing: 12) {
                Text("Fester Cooldown")
                    .font(.system(size: 17, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                Text("Immer dieselbe Pause nach einer erfolgreichen Zahlung. Abbrüche starten keinen Cooldown.")
                    .font(.system(size: 12, weight: .medium, design: .rounded))
                    .foregroundStyle(TimepayTheme.textSecondary)

                Picker("Dauer", selection: $preset) {
                    ForEach(CoolingWaitPreset.allCases) { p in
                        Text(p.label).tag(p)
                    }
                }
                .pickerStyle(.wheel)
                .frame(height: 120)
                .disabled(locked)

                if preset == .custom {
                    TimeWheels.Duration(title: "Individuell", totalSeconds: $customSeconds, maxMinutes: 60)
                        .disabled(locked)
                }

                Text("Aktuell gespeichert: \(PaymentService.lockLabel(settings.paymentCooldownSeconds))")
                    .font(.system(size: 12, weight: .medium, design: .rounded))
                    .foregroundStyle(TimepayTheme.textSecondary)
            }
        }
    }

    private var adaptiveSection: some View {
        GlassCard(padding: 16, corner: 20) {
            VStack(alignment: .leading, spacing: 14) {
                Toggle(isOn: $adaptiveOn) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Adaptive Zahlungssperre")
                            .font(.system(size: 17, weight: .bold, design: .rounded))
                            .foregroundStyle(.white)
                        Text("Je häufiger innerhalb des Zeitfensters, desto länger die nächste Pause.")
                            .font(.system(size: 12, weight: .medium, design: .rounded))
                            .foregroundStyle(TimepayTheme.textSecondary)
                    }
                }
                .tint(TimepayTheme.accentCyan)
                .disabled(locked)

                if adaptiveOn {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Zähl-Zeitraum")
                            .font(.system(size: 14, weight: .bold, design: .rounded))
                            .foregroundStyle(.white)
                        Text("Zahlungen weiter auseinander als dieser Zeitraum setzen die Stufe zurück.")
                            .font(.system(size: 12, weight: .medium, design: .rounded))
                            .foregroundStyle(TimepayTheme.textSecondary)

                        Picker("Fenster", selection: $windowPreset) {
                            ForEach(CoolingWaitPreset.allCases.filter { $0 != .none }) { p in
                                Text(p.label).tag(p)
                            }
                        }
                        .pickerStyle(.wheel)
                        .frame(height: 110)
                        .disabled(locked)

                        if windowPreset == .custom {
                            TimeWheels.Duration(title: "Fenster", totalSeconds: $windowCustom, maxMinutes: 180)
                                .disabled(locked)
                        }
                    }

                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Text("Wartezeiten pro Zahlung")
                                .font(.system(size: 14, weight: .bold, design: .rounded))
                                .foregroundStyle(.white)
                            Spacer()
                            if steps.count < AdaptivePayLock.maxSteps {
                                Button {
                                    steps.append(min(AdaptivePayLock.maxStepSeconds, (steps.last ?? 60) * 2))
                                    PaymentHaptics.soft()
                                } label: {
                                    Image(systemName: "plus.circle.fill")
                                        .foregroundStyle(TimepayTheme.accentCyan)
                                }
                                .buttonStyle(.plain)
                                .disabled(locked)
                            }
                        }
                        Text("1. Zahlung oft „Keine“. Ab der 2. Zahlung steigt die Sperre. Die letzte Stufe gilt weiter.")
                            .font(.system(size: 12, weight: .medium, design: .rounded))
                            .foregroundStyle(TimepayTheme.textSecondary)

                        ForEach(steps.indices, id: \.self) { idx in
                            stepRow(index: idx)
                        }
                    }

                    exampleHint
                }
            }
        }
    }

    private func stepRow(index: Int) -> some View {
        HStack(spacing: 10) {
            Text("\(index + 1). Zahlung")
                .font(.system(size: 14, weight: .bold, design: .rounded))
                .foregroundStyle(TimepayTheme.accentCyan)
            Spacer(minLength: 4)
            Menu {
                ForEach(stepMenuOptions, id: \.self) { sec in
                    Button(AdaptivePayLock.stepLabel(sec)) {
                        steps[index] = sec
                        PaymentHaptics.soft()
                    }
                }
            } label: {
                Text(AdaptivePayLock.stepLabel(steps[index]))
                    .font(.system(size: 14, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(Color.white.opacity(0.1), in: Capsule())
            }
            .disabled(locked)

            if steps.count > 1 {
                Button {
                    steps.remove(at: index)
                    PaymentHaptics.soft()
                } label: {
                    Image(systemName: "minus.circle.fill")
                        .foregroundStyle(TimepayTheme.danger.opacity(0.85))
                }
                .buttonStyle(.plain)
                .disabled(locked)
            }
        }
    }

    private var stepMenuOptions: [Int] {
        [0, 10, 30, 60, 120, 300, 600, 900, 1800, 3600]
    }

    private var exampleHint: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("So greift’s")
                .font(.system(size: 12, weight: .bold, design: .rounded))
                .foregroundStyle(TimepayTheme.textSecondary)
            ForEach(Array(steps.enumerated()), id: \.offset) { idx, wait in
                Text("\(idx + 1). Zahlung → \(AdaptivePayLock.stepLabel(wait))\(idx == 0 ? " (meist keine Pause)" : " bis zur nächsten")")
                    .font(.system(size: 12, weight: .medium, design: .rounded))
                    .foregroundStyle(.white.opacity(0.85))
            }
            Text("Länger als \(PaymentService.lockLabel(selectedWindowSeconds)) keine Zahlung → Stufe zurück auf 0.")
                .font(.system(size: 12, weight: .semibold, design: .rounded))
                .foregroundStyle(TimepayTheme.accentCyan)
                .padding(.top, 4)
        }
        .padding(.top, 4)
    }

    private var saveButton: some View {
        Button {
            save()
        } label: {
            Text("Speichern")
                .font(.system(size: 16, weight: .bold, design: .rounded))
                .foregroundStyle(.black)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
                .background(locked ? Color.white.opacity(0.25) : TimepayTheme.accentCyan, in: Capsule())
        }
        .buttonStyle(GlassPrimaryButtonStyle())
        .disabled(locked)
    }

    private func load() {
        let s = settings
        preset = CoolingWaitPreset.matching(seconds: s.paymentCooldownSeconds)
        if preset == .custom { customSeconds = max(0, s.paymentCooldownSeconds) }
        adaptiveOn = s.adaptivePayLockEnabled
        steps = AdaptivePayLock.parseSteps(s.adaptivePayEscalationCSV)
        windowPreset = CoolingWaitPreset.matching(seconds: s.adaptivePayWindowSeconds)
        if windowPreset == .none { windowPreset = .m5 }
        if windowPreset == .custom { windowCustom = max(60, s.adaptivePayWindowSeconds) }
    }

    private func save() {
        guard !locked else { return }
        let s = settings
        s.paymentCooldownSeconds = selectedFixedSeconds
        s.adaptivePayLockEnabled = adaptiveOn
        s.adaptivePayWindowSeconds = selectedWindowSeconds
        s.adaptivePayEscalationCSV = AdaptivePayLock.encodeSteps(steps)
        if !adaptiveOn {
            s.adaptivePayLockUntil = 0
            s.adaptivePayStrikeCount = 0
        }
        try? modelContext.save()
        toast = "Gespeichert"
        PaymentHaptics.success()
    }
}
