import SwiftUI
import SwiftData

struct AutoDonateSettingsView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    @State private var enabled = false
    @State private var paused = false
    @State private var modePercent = false
    @State private var percent = 5
    @State private var fixedMinutes = 5
    @State private var hour = 21
    @State private var toast = ""

    private var settings: AppSettings {
        PaymentService.shared.settings(in: modelContext)
    }

    private var lockCheck: (ok: Bool, message: String) {
        PaymentAuthorization.assertSettingsEditable(.autoDonate, in: modelContext)
    }

    private var locked: Bool { !lockCheck.ok }

    private var previewAmount: Int {
        let bal = PaymentService.shared.balance(in: modelContext)
        guard enabled, !paused, bal > 0 else { return 0 }
        if modePercent {
            let pct = TimepayAutomation.clampPercent(percent)
            return min(bal, Int((Double(bal) * Double(pct) / 100.0).rounded(.down)))
        }
        return min(bal, max(0, fixedMinutes))
    }

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 16) {
                    Text("Jeden Tag Minuten vom Wallet abgeben — symbolisch, keine Geldspende. Nie unter 0.")
                        .font(.system(size: 13, weight: .medium, design: .rounded))
                        .foregroundStyle(TimepayTheme.textSecondary)

                    if locked {
                        Text(lockCheck.message)
                            .font(.system(size: 13, weight: .semibold, design: .rounded))
                            .foregroundStyle(TimepayTheme.accentCyan)
                    }

                    GlassCard(padding: 14, corner: 18) {
                        VStack(alignment: .leading, spacing: 12) {
                            Toggle("Tägliche Zeitspende", isOn: $enabled)
                                .tint(TimepayTheme.accentCyan)
                                .foregroundStyle(.white)
                                .disabled(locked)
                            if enabled {
                                Toggle("Pausieren", isOn: $paused)
                                    .tint(TimepayTheme.accentCyan)
                                    .foregroundStyle(.white)
                                    .disabled(locked)
                            }
                        }
                    }

                    if enabled {
                        GlassCard(padding: 14, corner: 18) {
                            VStack(alignment: .leading, spacing: 12) {
                                Text("Betrag")
                                    .font(.system(size: 15, weight: .bold, design: .rounded))
                                    .foregroundStyle(.white)
                                Picker("Modus", selection: $modePercent) {
                                    Text("Feste Minuten").tag(false)
                                    Text("Prozent vom Wallet").tag(true)
                                }
                                .pickerStyle(.segmented)
                                .disabled(locked)

                                if modePercent {
                                    HStack {
                                        Text("\(percent) %")
                                            .font(.system(size: 20, weight: .bold, design: .rounded))
                                            .foregroundStyle(TimepayTheme.accentCyan)
                                        Spacer()
                                        Text("vom aktuellen Guthaben")
                                            .font(.system(size: 12, weight: .medium, design: .rounded))
                                            .foregroundStyle(TimepayTheme.textSecondary)
                                    }
                                    Slider(value: Binding(
                                        get: { Double(percent) },
                                        set: { percent = Int($0.rounded()) }
                                    ), in: 1...50, step: 1)
                                    .tint(TimepayTheme.accentCyan)
                                } else {
                                    TimeWheels.IntWheel(
                                        title: "Tägliche Spende",
                                        value: $fixedMinutes,
                                        range: 1...120,
                                        unit: "Min"
                                    )
                                }

                                Text("Vorschau heute: \(previewAmount) Min (bei aktuellem Guthaben)")
                                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                                    .foregroundStyle(TimepayTheme.textSecondary)
                            }
                        }

                        GlassCard(padding: 14, corner: 18) {
                            VStack(alignment: .leading, spacing: 10) {
                                Text("Uhrzeit")
                                    .font(.system(size: 15, weight: .bold, design: .rounded))
                                    .foregroundStyle(.white)
                                Text("Ab dieser Stunde (lokal), einmal pro Tag beim Öffnen von TIMEPAY.")
                                    .font(.system(size: 12, weight: .medium, design: .rounded))
                                    .foregroundStyle(TimepayTheme.textSecondary)
                                Picker("Stunde", selection: $hour) {
                                    ForEach(0..<24, id: \.self) { h in
                                        Text(String(format: "%02d:00", h)).tag(h)
                                    }
                                }
                                .pickerStyle(.wheel)
                                .frame(height: 120)
                            }
                        }
                    }

                    GlassCard(padding: 14, corner: 18) {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Bisher gespendet")
                                .font(.system(size: 13, weight: .semibold, design: .rounded))
                                .foregroundStyle(TimepayTheme.textSecondary)
                            Text("\(PaymentService.shared.donatedLifetime(in: modelContext)) Min")
                                .font(.system(size: 28, weight: .bold, design: .rounded))
                                .foregroundStyle(TimepayTheme.success)
                            Text("Jede Spende steht im Kontoauszug.")
                                .font(.system(size: 12, weight: .medium, design: .rounded))
                                .foregroundStyle(TimepayTheme.textSecondary)
                        }
                    }

                    Button(action: save) {
                        Text("Speichern")
                            .font(.system(size: 16, weight: .bold, design: .rounded))
                            .foregroundStyle(.black)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                            .background(locked ? Color.white.opacity(0.25) : TimepayTheme.accentCyan, in: Capsule())
                    }
                    .buttonStyle(GlassPrimaryButtonStyle())
                    .disabled(locked)

                    if !toast.isEmpty {
                        Text(toast)
                            .font(.system(size: 13, weight: .semibold, design: .rounded))
                            .foregroundStyle(TimepayTheme.success)
                    }
                }
                .padding(22)
            }
            .background(TimepayTheme.backgroundTop.ignoresSafeArea())
            .navigationTitle("Zeitspende")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Fertig") { dismiss() }
                        .foregroundStyle(TimepayTheme.accentCyan)
                }
            }
            .onAppear { load() }
        }
        .preferredColorScheme(.dark)
    }

    private func load() {
        let s = settings
        enabled = s.autoDonateEnabled
        paused = s.autoDonatePaused
        modePercent = s.autoDonateMode == "percent"
        percent = max(1, TimepayAutomation.clampPercent(s.autoDonatePercent))
        fixedMinutes = max(1, s.autoDonateFixedMinutes)
        hour = min(23, max(0, s.autoDonateHour))
    }

    private func save() {
        guard !locked else {
            toast = lockCheck.message
            PaymentHaptics.warning()
            return
        }
        let s = settings
        s.autoDonateEnabled = enabled
        s.autoDonatePaused = paused
        s.autoDonateMode = modePercent ? "percent" : "fixed"
        s.autoDonatePercent = TimepayAutomation.clampPercent(percent)
        s.autoDonateFixedMinutes = max(1, fixedMinutes)
        s.autoDonateHour = min(23, max(0, hour))
        try? modelContext.save()
        toast = "Gespeichert"
        PaymentHaptics.success()
        if enabled, !paused {
            _ = TimepayAutomation.applyDailyDonateIfNeeded(in: modelContext)
        }
    }
}
