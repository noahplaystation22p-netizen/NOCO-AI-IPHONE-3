import SwiftUI
import SwiftData

struct SettingsView: View {
    @Environment(\.modelContext) private var modelContext
    @State private var dailyLimit = 180
    @State private var defaultPay = 1
    @State private var soundEnabled = true
    @State private var unlockShortcut = "TIMEPAY-Unlock"
    @State private var debounce = 10
    @State private var testMessage = ""

    var body: some View {
        NavigationStack {
            ZStack {
                Color.clear
                Form {
                    Section("Limits") {
                        Stepper("Tageslimit: \(dailyLimit) Min", value: $dailyLimit, in: 30...600, step: 15)
                        Stepper("Standard-Zahlung: \(defaultPay) Min", value: $defaultPay, in: 1...120, step: 1)
                    }

                    Section {
                        TextField("Exakter Kurzbefehl-Name", text: $unlockShortcut)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                        Text("Nach erfolgreicher Zahlung startet TIMEPAY diesen Kurzbefehl im Hintergrund (z. B. dein Jomo Unlock für 1 Minute). Name muss 1:1 stimmen.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Button("Kurzbefehl jetzt testen") {
                            PaymentService.shared.openUnlockShortcut(named: unlockShortcut)
                            testMessage = "Kurzbefehl „\(unlockShortcut)“ gestartet"
                        }
                        if !testMessage.isEmpty {
                            Text(testMessage)
                                .font(.caption)
                                .foregroundStyle(TimepayTheme.accentBlueSoft)
                        }
                    } header: {
                        Text("Unlock-Kurzbefehl")
                    }

                    Section("Sicherheit") {
                        Stepper("Debounce: \(debounce) s", value: $debounce, in: 3...60)
                        Toggle("Zahlungssound", isOn: $soundEnabled)
                        Text("Zahlungen verlangen \(BiometricAuth.biometryLabel).")
                            .font(.caption)
                    }

                    Section("Hinweise") {
                        Text("NFC: Automation → TIMEPAY „1 Minute bezahlen“ → zweimal Lauter → Face ID → Unlock.")
                            .font(.caption)
                        Text("Unlock-Name muss 1:1 zu deinem Jomo-Kurzbefehl passen.")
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
        s.unlockShortcutName = unlockShortcut.trimmingCharacters(in: .whitespacesAndNewlines)
        s.debounceSeconds = debounce
        try? modelContext.save()
        testMessage = "Gespeichert"
    }
}
