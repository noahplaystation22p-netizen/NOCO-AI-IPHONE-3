import SwiftUI
import SwiftData

struct PaymentCooldownSettingsView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @State private var preset: CoolingWaitPreset = .none
    @State private var customSeconds = 120
    @State private var toast = ""

    private var settings: AppSettings {
        PaymentService.shared.settings(in: modelContext)
    }

    private var locked: Bool {
        !PaymentAuthorization.assertSettingsEditable(in: modelContext).ok
    }

    private var selectedSeconds: Int {
        preset == .custom ? max(0, customSeconds) : max(0, preset.seconds)
    }

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 16) {
                Text("Nach einer erfolgreichen Auszahlung kurz keine weitere Zahlung. Abbrüche starten keinen Cooldown.")
                    .font(.system(size: 13, weight: .medium, design: .rounded))
                    .foregroundStyle(TimepayTheme.textSecondary)

                if let until = settings.paymentCooldownEndDate {
                    Text("Aktiver Cooldown bis \(until.formatted(date: .omitted, time: .shortened))")
                        .font(.system(size: 14, weight: .bold, design: .rounded))
                        .foregroundStyle(TimepayTheme.accentCyan)
                }

                Picker("Dauer", selection: $preset) {
                    ForEach(CoolingWaitPreset.allCases) { p in
                        Text(p.label).tag(p)
                    }
                }
                .pickerStyle(.wheel)
                .frame(height: 140)
                .disabled(locked)

                if preset == .custom {
                    Stepper("\(customSeconds) Sekunden", value: $customSeconds, in: 0...3600, step: 10)
                        .foregroundStyle(.white)
                        .disabled(locked)
                }

                Text("Aktuell: \(PaymentService.lockLabel(settings.paymentCooldownSeconds))")
                    .font(.system(size: 13, weight: .medium, design: .rounded))
                    .foregroundStyle(TimepayTheme.textSecondary)

                if locked {
                    Text(PaymentAuthorization.assertSettingsEditable(in: modelContext).message)
                        .foregroundStyle(TimepayTheme.accentCyan)
                }

                Spacer()

                Button {
                    guard !locked else { return }
                    let s = settings
                    s.paymentCooldownSeconds = selectedSeconds
                    try? modelContext.save()
                    toast = "Gespeichert"
                    PaymentHaptics.success()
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

                if !toast.isEmpty {
                    Text(toast).foregroundStyle(TimepayTheme.success)
                        .font(.system(size: 13, weight: .semibold, design: .rounded))
                }
            }
            .padding(22)
            .background(TimepayTheme.backgroundTop.ignoresSafeArea())
            .navigationTitle("Payment Cooldown")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Fertig") { dismiss() }
                        .foregroundStyle(TimepayTheme.accentCyan)
                }
            }
            .onAppear {
                preset = CoolingWaitPreset.matching(seconds: settings.paymentCooldownSeconds)
                if preset == .custom { customSeconds = max(0, settings.paymentCooldownSeconds) }
            }
        }
        .preferredColorScheme(.dark)
    }
}
