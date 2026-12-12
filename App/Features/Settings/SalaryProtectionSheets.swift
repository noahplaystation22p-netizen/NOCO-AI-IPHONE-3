import SwiftUI

struct SalaryEditSheet: View {
    let enabled: Bool
    let amount: Int
    let frequency: SalaryFrequency
    let payHour: Int
    let weekday: Int
    let monthDay: Int
    var onSave: (Bool, Int, SalaryFrequency, Int, Int, Int) -> Void
    var onCancel: () -> Void

    @State private var isOn = false
    @State private var value = 60
    @State private var freq = SalaryFrequency.weekly
    @State private var hour = 8
    @State private var weekDay = 6
    @State private var monthDayValue = 1
    @State private var step = 0
    @State private var busy = false
    @State private var error = ""

    private var schedulePreview: String {
        let h = AppDayClock.hourLabel(hour)
        switch freq {
        case .daily: return "Jeden Tag um \(h)"
        case .weekly: return "Jeden \(AppDayClock.weekdayTitle(weekDay)) um \(h)"
        case .monthly: return "Am \(monthDayValue). um \(h)"
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Gehalt ändern")
                .font(.system(size: 22, weight: .bold, design: .rounded))
                .foregroundStyle(.white)

            if step == 0 {
                Toggle(isOn: $isOn) {
                    Text("Gehalt automatisch gutschreiben")
                        .foregroundStyle(.white)
                }
                .tint(TimepayTheme.accentCyan)
                if isOn {
                    Stepper("\(value) Minuten", value: $value, in: 5...1000, step: 5)
                        .foregroundStyle(.white)

                    Picker("Rhythmus", selection: $freq) {
                        ForEach(SalaryFrequency.allCases) { f in
                            Text(f.title).tag(f)
                        }
                    }
                    .pickerStyle(.segmented)

                    VStack(alignment: .leading, spacing: 10) {
                        Text("Wann?")
                            .font(.system(size: 13, weight: .bold, design: .rounded))
                            .foregroundStyle(TimepayTheme.textSecondary)

                        if freq == .weekly {
                            Picker("Wochentag", selection: $weekDay) {
                                ForEach(1...7, id: \.self) { d in
                                    Text(AppDayClock.weekdayTitle(d)).tag(d)
                                }
                            }
                            .pickerStyle(.menu)
                            .tint(TimepayTheme.accentCyan)
                        }

                        if freq == .monthly {
                            Stepper("Am \(monthDayValue). des Monats", value: $monthDayValue, in: 1...31)
                                .foregroundStyle(.white)
                            Text("In kurzen Monaten z. B. am letzten Tag.")
                                .font(.system(size: 11, weight: .medium, design: .rounded))
                                .foregroundStyle(TimepayTheme.textSecondary)
                        }

                        Picker("Uhrzeit", selection: $hour) {
                            ForEach(0..<24, id: \.self) { h in
                                Text(AppDayClock.hourLabel(h)).tag(h)
                            }
                        }
                        .pickerStyle(.wheel)
                        .frame(height: 110)

                        Text(schedulePreview)
                            .font(.system(size: 14, weight: .semibold, design: .rounded))
                            .foregroundStyle(TimepayTheme.accentCyan)
                    }
                    .padding(.top, 4)
                }
            } else {
                Text(isOn ? "\(value) Min · \(schedulePreview)" : "Gehalt aus")
                    .font(.system(size: 16, weight: .semibold, design: .rounded))
                    .foregroundStyle(.white)
                Text("Speichern ändert nur das Gehalt. Der Änderungsschutz sperrt sofort, sobald du ihn aktivierst.")
                    .font(.system(size: 13, weight: .medium, design: .rounded))
                    .foregroundStyle(TimepayTheme.textSecondary)
            }

            if !error.isEmpty {
                Text(error)
                    .font(.system(size: 13, weight: .semibold, design: .rounded))
                    .foregroundStyle(TimepayTheme.danger)
            }

            Spacer()

            Button { advance() } label: {
                Text(step == 0 ? "Weiter" : "Mit \(BiometricAuth.biometryLabel) speichern")
                    .font(.system(size: 16, weight: .bold, design: .rounded))
                    .foregroundStyle(.black)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .background(TimepayTheme.accentCyan, in: Capsule())
            }
            .buttonStyle(GlassPrimaryButtonStyle())
            .disabled(busy)

            Button("Abbrechen", action: onCancel)
                .font(.system(size: 14, weight: .semibold, design: .rounded))
                .foregroundStyle(TimepayTheme.textSecondary)
                .frame(maxWidth: .infinity)
        }
        .padding(22)
        .background(TimepayTheme.backgroundTop.ignoresSafeArea())
        .preferredColorScheme(.dark)
        .onAppear {
            isOn = enabled
            value = amount
            freq = frequency
            hour = payHour
            weekDay = weekday
            monthDayValue = monthDay
        }
    }

    private func advance() {
        if step == 0 {
            step = 1
            PaymentHaptics.light()
            return
        }
        busy = true
        Task {
            let ok = await BiometricAuth.authorizeSensitive(
                reason: "Gehalt mit \(BiometricAuth.biometryLabel) ändern"
            )
            await MainActor.run {
                busy = false
                guard ok else {
                    error = "Abgebrochen"
                    PaymentHaptics.error()
                    return
                }
                onSave(isOn, value, freq, hour, weekDay, monthDayValue)
            }
        }
    }
}

/// Configure when Daily Quests roll over to a new day.
struct QuestDayResetSheet: View {
    let currentHour: Int
    var onSave: (Int) -> Void
    var onCancel: () -> Void

    @State private var hour = 4

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Quest-Tageswechsel")
                .font(.system(size: 22, weight: .bold, design: .rounded))
                .foregroundStyle(.white)

            Text("Ab dieser Uhrzeit zählen Quests als neuer Tag — praktisch, wenn du oft nach Mitternacht noch wach bist.")
                .font(.system(size: 14, weight: .medium, design: .rounded))
                .foregroundStyle(TimepayTheme.textSecondary)

            Picker("Uhrzeit", selection: $hour) {
                ForEach(0..<24, id: \.self) { h in
                    Text(AppDayClock.hourLabel(h)).tag(h)
                }
            }
            .pickerStyle(.wheel)
            .frame(height: 140)

            Text("Beispiel: \(AppDayClock.hourLabel(hour)) — bis dahin gehört die Nacht noch zum Vortag.")
                .font(.system(size: 13, weight: .medium, design: .rounded))
                .foregroundStyle(TimepayTheme.accentCyan)

            Spacer()

            Button {
                onSave(hour)
            } label: {
                Text("Speichern")
                    .font(.system(size: 16, weight: .bold, design: .rounded))
                    .foregroundStyle(.black)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .background(TimepayTheme.accentCyan, in: Capsule())
            }
            .buttonStyle(GlassPrimaryButtonStyle())

            Button("Abbrechen", action: onCancel)
                .font(.system(size: 14, weight: .semibold, design: .rounded))
                .foregroundStyle(TimepayTheme.textSecondary)
                .frame(maxWidth: .infinity)
        }
        .padding(22)
        .background(TimepayTheme.backgroundTop.ignoresSafeArea())
        .preferredColorScheme(.dark)
        .onAppear { hour = currentHour }
    }
}
