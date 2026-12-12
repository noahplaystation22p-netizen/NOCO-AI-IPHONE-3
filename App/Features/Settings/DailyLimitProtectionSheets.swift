import SwiftUI
import SwiftData

struct DailyLimitEditSheet: View {
    let current: Int
    var onSave: (Int) -> Void
    var onCancel: () -> Void

    @State private var value: Int = 180
    @State private var step = 0
    @State private var busy = false
    @State private var error = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Tageslimit ändern")
                .font(.system(size: 22, weight: .bold, design: .rounded))
                .foregroundStyle(.white)

            if step == 0 {
                Stepper("\(value) Minuten pro Tag", value: $value, in: 10...600, step: 10)
                    .foregroundStyle(.white)
                Text("Aktuell: \(current) Min")
                    .font(.system(size: 13, weight: .medium, design: .rounded))
                    .foregroundStyle(TimepayTheme.textSecondary)
            } else {
                Text("\(current) Min → \(value) Min")
                    .font(.system(size: 16, weight: .semibold, design: .rounded))
                    .foregroundStyle(.white)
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
        .onAppear { value = current }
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
                onSave(value)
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
                    Stepper("Eigene Dauer: \(customHours) Std", value: $customHours, in: 1...720)
                        .foregroundStyle(.white)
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
