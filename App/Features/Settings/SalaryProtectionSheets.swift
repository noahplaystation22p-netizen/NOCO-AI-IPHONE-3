import SwiftUI

struct SalaryEditSheet: View {
    let enabled: Bool
    let amount: Int
    let frequency: SalaryFrequency
    var onSave: (Bool, Int, SalaryFrequency) -> Void
    var onCancel: () -> Void

    @State private var isOn = false
    @State private var value = 60
    @State private var freq = SalaryFrequency.weekly
    @State private var step = 0
    @State private var busy = false
    @State private var error = ""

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
                }
            } else {
                Text(isOn ? "\(value) Min · \(freq.title)" : "Gehalt aus")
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
                onSave(isOn, value, freq)
            }
        }
    }
}
