import SwiftUI
import SwiftData

struct SettingsView: View {
    @Environment(\.modelContext) private var modelContext
    @State private var dailyLimit = 180
    @State private var defaultPay = 15
    @State private var soundEnabled = true
    @State private var unlockShortcut = "TIMEPAY-Unlock"
    @State private var debounce = 10

    var body: some View {
        NavigationStack {
            ZStack {
                Color.clear
                Form {
                    Section("Limits") {
                        Stepper("Tageslimit: \(dailyLimit) Min", value: $dailyLimit, in: 30...600, step: 15)
                        Stepper("Standard-Zahlung: \(defaultPay) Min", value: $defaultPay, in: 5...120, step: 5)
                    }

                    Section("Freischaltung") {
                        TextField("Unlock-Kurzbefehl", text: $unlockShortcut)
                        Text("Nach erfolgreicher In-App-Zahlung wird shortcuts://run-shortcut mit diesem Namen geöffnet.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }

                    Section("Sicherheit") {
                        Stepper("Debounce: \(debounce) s", value: $debounce, in: 3...60)
                        Toggle("Zahlungssound", isOn: $soundEnabled)
                    }

                    Section("Sicherheit & Sound") {
                        Text("Zahlungen verlangen \(BiometricAuth.biometryLabel) vor NFC/Abbuchung.")
                            .font(.caption)
                        Text("Bei Erfolg spielt TIMEPAY einen Apple-Pay-ähnlichen Zahlungssound.")
                            .font(.caption)
                    }

                    Section("Hinweise") {
                        Text("Echte App-Sperre läuft über Jomo + Kurzbefehle. Siehe Docs/SHORTCUTS_JOMO.md.")
                            .font(.caption)
                        Text("Family Controls ist in diesem Build nicht enthalten (Free Personal Team).")
                            .font(.caption)
                    }

                    Button("Speichern") { save() }
                }
                .scrollContentBackground(.hidden)
                .navigationTitle("Einstellungen")
                .onAppear(perform: load)
            }
        }
    }

    private func load() {
        let s = PaymentService.shared.settings(in: modelContext)
        dailyLimit = s.dailyLimitMinutes
        defaultPay = s.defaultPayMinutes
        soundEnabled = s.soundEnabled
        unlockShortcut = s.unlockShortcutName
        debounce = s.debounceSeconds
    }

    private func save() {
        let s = PaymentService.shared.settings(in: modelContext)
        s.dailyLimitMinutes = dailyLimit
        s.defaultPayMinutes = defaultPay
        s.soundEnabled = soundEnabled
        s.unlockShortcutName = unlockShortcut
        s.debounceSeconds = debounce
        try? modelContext.save()
    }
}
