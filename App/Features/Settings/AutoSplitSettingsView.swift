import SwiftUI
import SwiftData

struct AutoSplitSettingsView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @State private var percents: [AutoSplitIncome: Int] = [:]
    @State private var toast = ""

    private var settings: AppSettings {
        PaymentService.shared.settings(in: modelContext)
    }

    private var savingsOpen: Bool {
        PaymentService.shared.isSavingsOpen(in: modelContext)
    }

    private var lockCheck: (ok: Bool, message: String) {
        PaymentAuthorization.assertSettingsEditable(.autoSplit, in: modelContext)
    }

    private var locked: Bool { !lockCheck.ok }

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 16) {
                    Text("Anteil neuer Minuten wandert automatisch aufs Sparkonto. Das ist eine Umbuchung — keine Extra-Minuten.")
                        .font(.system(size: 13, weight: .medium, design: .rounded))
                        .foregroundStyle(TimepayTheme.textSecondary)

                    if locked {
                        Text(lockCheck.message)
                            .font(.system(size: 13, weight: .semibold, design: .rounded))
                            .foregroundStyle(TimepayTheme.accentCyan)
                    }

                    if !savingsOpen {
                        Text("Sparkonto ist noch nicht eröffnet — Verteilung startet erst danach.")
                            .font(.system(size: 13, weight: .semibold, design: .rounded))
                            .foregroundStyle(Color.orange)
                    }

                    ForEach(AutoSplitIncome.allCases) { source in
                        sourceCard(source)
                    }
                    .disabled(locked)
                    .opacity(locked ? 0.55 : 1)

                    Text("Beispiel: Gehalt 50 % → von 20 Min landen 10 Min auf dem Sparkonto.")
                        .font(.system(size: 12, weight: .medium, design: .rounded))
                        .foregroundStyle(TimepayTheme.textSecondary)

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
            .navigationTitle("Minutenverteilung")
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

    private func sourceCard(_ source: AutoSplitIncome) -> some View {
        let value = Binding(
            get: { percents[source, default: 0] },
            set: { percents[source] = TimepayAutomation.clampPercent($0) }
        )
        return GlassCard(padding: 14, corner: 18) {
            VStack(alignment: .leading, spacing: 10) {
                Label(source.title, systemImage: source.icon)
                    .font(.system(size: 16, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                Text(source.subtitle)
                    .font(.system(size: 12, weight: .medium, design: .rounded))
                    .foregroundStyle(TimepayTheme.textSecondary)

                HStack(spacing: 8) {
                    ForEach([0, 25, 50, 75, 100], id: \.self) { p in
                        Button {
                            percents[source] = p
                            PaymentHaptics.soft()
                        } label: {
                            Text(p == 0 ? "0 %" : "\(p) %")
                                .font(.system(size: 12, weight: .bold, design: .rounded))
                                .foregroundStyle(value.wrappedValue == p ? .black : .white)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 8)
                                .background(
                                    value.wrappedValue == p ? TimepayTheme.accentCyan : Color.white.opacity(0.1),
                                    in: Capsule()
                                )
                        }
                        .buttonStyle(.plain)
                    }
                }

                HStack {
                    Text("Individuell")
                        .font(.system(size: 13, weight: .medium, design: .rounded))
                        .foregroundStyle(TimepayTheme.textSecondary)
                    Spacer()
                    Text("\(value.wrappedValue) % → Spar")
                        .font(.system(size: 13, weight: .bold, design: .rounded))
                        .foregroundStyle(TimepayTheme.accentCyan)
                        .monospacedDigit()
                }
                Slider(value: Binding(
                    get: { Double(value.wrappedValue) },
                    set: { value.wrappedValue = Int($0.rounded()) }
                ), in: 0...100, step: 5)
                .tint(TimepayTheme.accentCyan)
            }
        }
    }

    private func load() {
        let s = settings
        for source in AutoSplitIncome.allCases {
            percents[source] = TimepayAutomation.percent(for: source, settings: s)
        }
    }

    private func save() {
        guard !locked else {
            toast = lockCheck.message
            PaymentHaptics.warning()
            return
        }
        let s = settings
        for source in AutoSplitIncome.allCases {
            TimepayAutomation.setPercent(percents[source, default: 0], for: source, settings: s)
        }
        try? modelContext.save()
        toast = "Gespeichert"
        PaymentHaptics.success()
    }
}
