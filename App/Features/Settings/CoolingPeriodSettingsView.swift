import SwiftUI
import SwiftData

struct CoolingPeriodSettingsView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \CoolingRule.amountMinutes) private var rules: [CoolingRule]
    @State private var toast = ""

    private var lockCheck: (ok: Bool, message: String) {
        PaymentAuthorization.assertSettingsEditable(.cooling, in: modelContext)
    }

    private var locked: Bool { !lockCheck.ok }

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 14) {
                    Text("Vor der Auszahlung warten. Der Betrag wird reserviert — erst nach Countdown + Face ID wird gezahlt.")
                        .font(.system(size: 13, weight: .medium, design: .rounded))
                        .foregroundStyle(TimepayTheme.textSecondary)

                    Text("Passt kein Betrag exakt, gilt die höchste Regel ≤ Betrag — sonst die kleinste Regel darüber (nie unbemerkt kürzer).")
                        .font(.system(size: 12, weight: .medium, design: .rounded))
                        .foregroundStyle(TimepayTheme.textSecondary)

                    ForEach(rules, id: \.id) { rule in
                        GlassCard(padding: 14, corner: 18) {
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("\(rule.amountMinutes) Min Auszahlung")
                                        .font(.system(size: 15, weight: .semibold, design: .rounded))
                                        .foregroundStyle(.white)
                                    Text(waitLabel(rule.waitSeconds))
                                        .font(.system(size: 12, weight: .medium, design: .rounded))
                                        .foregroundStyle(TimepayTheme.accentCyan)
                                }
                                Spacer()
                                if !locked {
                                    Button(role: .destructive) {
                                        modelContext.delete(rule)
                                        try? modelContext.save()
                                        PaymentService.shared.reconcileCoolingReservations(in: modelContext)
                                    } label: {
                                        Image(systemName: "trash")
                                            .foregroundStyle(TimepayTheme.danger)
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                    }

                    if PaymentAuthorization.hasActiveReservation(in: modelContext) {
                        Button {
                            let n = PaymentService.shared.cancelAllCoolingReservations(in: modelContext)
                            toast = n > 0 ? "Offene Cooling-Reservierung abgebrochen" : ""
                            PaymentHaptics.soft()
                        } label: {
                            Text("Offene Cooling-Zahlung abbrechen")
                                .font(.system(size: 14, weight: .semibold, design: .rounded))
                                .foregroundStyle(TimepayTheme.danger)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 12)
                                .background(Color.white.opacity(0.06), in: Capsule())
                        }
                        .buttonStyle(.plain)
                    }

                    if !locked {
                        addRuleBlock
                    } else {
                        Text(lockCheck.message)
                            .font(.system(size: 13, weight: .semibold, design: .rounded))
                            .foregroundStyle(TimepayTheme.accentCyan)
                    }

                    if !toast.isEmpty {
                        Text(toast).foregroundStyle(TimepayTheme.danger)
                    }
                }
                .padding(20)
            }
            .background(TimepayTheme.backgroundTop.ignoresSafeArea())
            .navigationTitle("Cooling Period")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Fertig") { dismiss() }
                        .foregroundStyle(TimepayTheme.accentCyan)
                }
            }
        }
        .preferredColorScheme(.dark)
        .onAppear {
            PaymentService.shared.reconcileCoolingReservations(in: modelContext)
        }
    }

    @State private var newAmount = 10
    @State private var preset: CoolingWaitPreset = .m1
    @State private var customSeconds = 90

    private var addRuleBlock: some View {
        GlassCard(padding: 14, corner: 18) {
            VStack(alignment: .leading, spacing: 10) {
                Text("Regel hinzufügen")
                    .font(.system(size: 14, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                TimeWheels.IntWheel(title: "Betrag", value: $newAmount, range: 1...120, unit: "Min")
                Text("Wartezeit")
                    .font(.system(size: 14, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                Picker("Wartezeit", selection: $preset) {
                    ForEach(CoolingWaitPreset.allCases) { p in
                        Text(p.label).tag(p)
                    }
                }
                .pickerStyle(.wheel)
                .frame(height: 120)
                .tint(TimepayTheme.accentCyan)
                .accessibilityLabel("Wartezeit")
                if preset == .custom {
                    TimeWheels.Duration(title: "Wartezeit", totalSeconds: $customSeconds, maxMinutes: 60)
                }
                Button("Speichern") {
                    let wait = preset == .custom ? max(5, customSeconds) : max(0, preset.seconds)
                    if rules.contains(where: { $0.amountMinutes == newAmount }) {
                        toast = "Betrag schon vorhanden"
                        return
                    }
                    modelContext.insert(CoolingRule(amountMinutes: newAmount, waitSeconds: wait, sortOrder: rules.count))
                    try? modelContext.save()
                    toast = ""
                }
                .font(.system(size: 14, weight: .semibold, design: .rounded))
                .foregroundStyle(TimepayTheme.accentCyan)
            }
        }
    }

    private func waitLabel(_ seconds: Int) -> String {
        if seconds == 0 { return "Wartezeit: keine" }
        if seconds < 60 { return "Wartezeit: \(seconds) Sekunden" }
        if seconds % 60 == 0 { return "Wartezeit: \(seconds / 60) Min" }
        return "Wartezeit: \(seconds) s"
    }
}
