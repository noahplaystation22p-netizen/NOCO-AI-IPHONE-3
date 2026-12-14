import SwiftUI
import SwiftData

struct DailyLimitEditSheet: View {
    let current: Int
    var splitEnabled: Bool
    var weekdayMinutes: Int
    var weekendMinutes: Int
    var onSaveSingle: (Int) -> Void
    var onSaveSplit: (_ enabled: Bool, _ weekday: Int, _ weekend: Int) -> Void
    var onCancel: () -> Void

    @State private var value: Int = 180
    @State private var splitOn = false
    @State private var weekday = 180
    @State private var weekend = 240
    @State private var step = 0
    @State private var busy = false
    @State private var error = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Tageslimit ändern")
                .font(.system(size: 22, weight: .bold, design: .rounded))
                .foregroundStyle(.white)

            if step == 0 {
                Toggle(isOn: $splitOn) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Wochenende getrennt")
                            .font(.system(size: 15, weight: .semibold, design: .rounded))
                            .foregroundStyle(.white)
                        Text("Mo–Fr und Sa–So eigene Limits")
                            .font(.system(size: 12, weight: .medium, design: .rounded))
                            .foregroundStyle(TimepayTheme.textSecondary)
                    }
                }
                .tint(TimepayTheme.accentCyan)

                if splitOn {
                    TimeWheels.IntWheel(title: "Mo–Fr", value: $weekday, range: 10...600, unit: "Min", step: 10)
                    TimeWheels.IntWheel(title: "Sa–So", value: $weekend, range: 10...600, unit: "Min", step: 10)
                } else {
                    TimeWheels.IntWheel(title: "Tageslimit", value: $value, range: 10...600, unit: "Min", step: 10)
                    Text("Aktuell: \(current) Min")
                        .font(.system(size: 13, weight: .medium, design: .rounded))
                        .foregroundStyle(TimepayTheme.textSecondary)
                }
            } else {
                if splitOn {
                    Text("Mo–Fr \(weekday) Min · Sa–So \(weekend) Min")
                        .font(.system(size: 16, weight: .semibold, design: .rounded))
                        .foregroundStyle(.white)
                } else {
                    Text("\(current) Min → \(value) Min")
                        .font(.system(size: 16, weight: .semibold, design: .rounded))
                        .foregroundStyle(.white)
                }
                Text("Speichern ändert nur das Limit. Der Änderungsschutz sperrt sofort, sobald du ihn aktivierst — nicht erst nach der nächsten Limit-Änderung.")
                    .font(.system(size: 13, weight: .medium, design: .rounded))
                    .foregroundStyle(TimepayTheme.textSecondary)
            }

            if !error.isEmpty {
                Text(error).foregroundStyle(TimepayTheme.danger)
                    .font(.system(size: 13, weight: .semibold, design: .rounded))
            }

            Spacer()

            Button {
                advance()
            } label: {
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
            value = current
            splitOn = splitEnabled
            weekday = max(10, weekdayMinutes)
            weekend = max(10, weekendMinutes)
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
            let ok = await BiometricAuth.authorizeSensitive(reason: "Tageslimit mit \(BiometricAuth.biometryLabel) ändern")
            await MainActor.run {
                busy = false
                guard ok else {
                    error = "Abgebrochen"
                    PaymentHaptics.error()
                    return
                }
                if splitOn {
                    onSaveSplit(true, weekday, weekend)
                } else if splitEnabled {
                    // Turning split off → single value.
                    onSaveSplit(false, value, value)
                } else {
                    onSaveSingle(value)
                }
            }
        }
    }
}

struct LimitLockEditSheet: View {
    let currentSeconds: Int
    var onSave: (Int) -> Void
    var onCancel: () -> Void

    @State private var preset: LimitLockPreset = .none
    @State private var customHours = 3
    @State private var step = 0
    @State private var busy = false
    @State private var error = ""

    private var selectedSeconds: Int {
        preset == .custom ? max(1, customHours) * 3600 : max(0, preset.seconds)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Änderungsschutz")
                .font(.system(size: 22, weight: .bold, design: .rounded))
                .foregroundStyle(.white)

            if step == 0 {
                Picker("Dauer", selection: $preset) {
                    ForEach(LimitLockPreset.allCases) { p in
                        Text(p.label).tag(p)
                    }
                }
                .pickerStyle(.wheel)
                .frame(height: 140)
                if preset == .custom {
                    TimeWheels.IntWheel(title: "Eigene Dauer", value: $customHours, range: 1...720, unit: "Std")
                }
                Text("Sobald aktiv: das aktuelle Tageslimit ist sofort gesperrt. Verkürzungen gelten erst nach Ablauf.")
                    .font(.system(size: 12, weight: .medium, design: .rounded))
                    .foregroundStyle(TimepayTheme.textSecondary)
            } else {
                Text("Neu: \(PaymentService.lockLabel(selectedSeconds))")
                    .font(.system(size: 16, weight: .semibold, design: .rounded))
                    .foregroundStyle(.white)
                Text(selectedSeconds > 0
                     ? "Das aktuelle Tageslimit wird sofort gesperrt — ohne weitere Änderung."
                     : "Änderungsschutz wird ausgeschaltet.")
                    .font(.system(size: 13, weight: .medium, design: .rounded))
                    .foregroundStyle(TimepayTheme.textSecondary)
            }

            if !error.isEmpty {
                Text(error).foregroundStyle(TimepayTheme.danger)
                    .font(.system(size: 13, weight: .semibold, design: .rounded))
            }

            Spacer()

            Button {
                advance()
            } label: {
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
            preset = LimitLockPreset.matching(seconds: currentSeconds)
            if preset == .custom {
                customHours = max(1, currentSeconds / 3600)
            }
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
            let ok = await BiometricAuth.authorizeSensitive(reason: "Änderungsschutz mit \(BiometricAuth.biometryLabel) anpassen")
            await MainActor.run {
                busy = false
                guard ok else {
                    error = "Abgebrochen"
                    PaymentHaptics.error()
                    return
                }
                onSave(selectedSeconds)
            }
        }
    }
}
