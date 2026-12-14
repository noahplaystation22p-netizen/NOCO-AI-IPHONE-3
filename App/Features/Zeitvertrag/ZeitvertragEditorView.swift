import SwiftUI
import SwiftData

struct ZeitvertragEditorView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Bindable var contract: Zeitvertrag
    @Binding var days: Int
    var onFinished: (_ ok: Bool, _ message: String) -> Void

    @State private var showGate = false

    private var econ: ZeitvertragEconomics {
        ZeitvertragService.previewEconomics(for: contract, days: days)
    }

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 16) {
                    TextField("Titel", text: $contract.title)
                        .font(.system(size: 18, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                        .padding(12)
                        .background(Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 12))

                    GlassCard(padding: 14, corner: 18) {
                        VStack(alignment: .leading, spacing: 10) {
                            Text("Laufzeit: \(days) Tage")
                                .font(.system(size: 15, weight: .bold, design: .rounded))
                                .foregroundStyle(.white)
                            Slider(value: Binding(
                                get: { Double(days) },
                                set: { days = Int($0.rounded()) }
                            ), in: 1...30, step: 1)
                            .tint(TimepayTheme.accentCyan)
                            Text(econ.eligibleForReward
                                 ? "Einsatz \(econ.entryFee) · Belohnung \(econ.rewardMinutes) · Strafe \(econ.penaltyMinutes) Min"
                                 : "Unter \(ZeitvertragService.minDaysForReward) Tagen: kein Reward, Strafe trotzdem \(econ.penaltyMinutes) Min")
                                .font(.system(size: 12, weight: .semibold, design: .rounded))
                                .foregroundStyle(TimepayTheme.accentCyan)
                            let sev = Int((ZeitvertragService.severityScore(for: contract, days: days) * 100).rounded())
                            Text("Schwierigkeit \(sev)% — strengere Werte → mehr Belohnung")
                                .font(.system(size: 11, weight: .medium, design: .rounded))
                                .foregroundStyle(TimepayTheme.textSecondary)
                        }
                    }

                    ruleSection

                    remindersSection

                    Button {
                        try? modelContext.save()
                        showGate = true
                    } label: {
                        Text("Weiter zur Unterschrift")
                            .font(.system(size: 16, weight: .bold, design: .rounded))
                            .foregroundStyle(.black)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                            .background(TimepayTheme.accentCyan, in: Capsule())
                    }
                    .buttonStyle(GlassPrimaryButtonStyle())
                }
                .padding(20)
            }
            .background(TimepayTheme.backgroundTop.ignoresSafeArea())
            .navigationTitle("Vertrag gestalten")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Abbrechen") { dismiss() }
                        .foregroundStyle(TimepayTheme.accentCyan)
                }
            }
            .fullScreenCover(isPresented: $showGate) {
                ZeitvertragCommitGate(contract: contract, days: days) { ok, message in
                    showGate = false
                    onFinished(ok, message)
                    if ok { dismiss() }
                }
            }
        }
        .preferredColorScheme(.dark)
    }

    private var ruleSection: some View {
        GlassCard(padding: 14, corner: 18) {
            VStack(alignment: .leading, spacing: 12) {
                Text("Regeln (nur angehakte gelten)")
                    .font(.system(size: 14, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)

                toggleRule("Tageslimit", isOn: $contract.ruleDailyLimit) {
                    TimeWheels.IntWheel(title: "Max. ausgeben", value: $contract.dailyLimitMinutes, range: 1...180, unit: "Min")
                }
                toggleRule("Min. verdienen / Tag", isOn: $contract.ruleMinEarnDaily) {
                    TimeWheels.IntWheel(title: "Mindestens", value: $contract.minEarnDailyMinutes, range: 1...120, unit: "Min")
                }
                toggleRule("Min. Quests / Tag", isOn: $contract.ruleMinQuestsDaily) {
                    TimeWheels.IntWheel(title: "Anzahl", value: $contract.minQuestsDaily, range: 1...15, unit: "")
                }
                toggleRule("Payment Cooldown", isOn: $contract.rulePaymentCooldown) {
                    TimeWheels.Duration(title: "Pause nach Zahlung (ab 1 s)", totalSeconds: $contract.paymentCooldownSeconds, maxMinutes: 90)
                }
                toggleRule("Adaptive Sperre", isOn: $contract.ruleAdaptiveLock) {
                    Text("Steigende Wartezeit bei Ketten-Pays (Standard-Stufen).")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                toggleRule("Cooling einfrieren", isOn: $contract.ruleFreezeCooling) {
                    Text("Aktuelle Bedenkzeit-Regeln bleiben während des Vertrags.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                toggleRule("Zeitplan-Sperre", isOn: $contract.ruleSchedule) {
                    HStack {
                        Picker("Von", selection: $contract.scheduleStartHour) {
                            ForEach(0..<24, id: \.self) { Text(String(format: "%02d", $0)).tag($0) }
                        }
                        Text("–")
                        Picker("Bis", selection: $contract.scheduleEndHour) {
                            ForEach(0..<24, id: \.self) { Text(String(format: "%02d", $0)).tag($0) }
                        }
                    }
                }
                toggleRule("Tägliche Zeitspende", isOn: $contract.ruleAutoDonate) {
                    TimeWheels.IntWheel(title: "Feste Min", value: $contract.autoDonateFixedMinutes, range: 1...60, unit: "Min")
                }
                toggleRule("Auf Sparkonto verteilen", isOn: $contract.ruleAutoSplit) {
                    Text("Gehalt \(contract.autoSplitSalaryPercent)% · Quest \(contract.autoSplitQuestPercent)% · Freeze \(contract.autoSplitFreezePercent)%")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                toggleRule("Gehalt anpassen", isOn: $contract.ruleSalaryOverride) {
                    TimeWheels.IntWheel(title: "Gehalt", value: $contract.salaryAmountMinutes, range: 5...600, unit: "Min")
                }
                toggleRule("Tages-Freeze (Hinweis)", isOn: $contract.ruleDailyFreezeMinutes) {
                    VStack(alignment: .leading, spacing: 6) {
                        TimeWheels.IntWheel(title: "Freeze", value: $contract.dailyFreezeMinutes, range: 5...120, unit: "Min")
                        Text("Noch kein Auto-Freeze — nur täglicher Reminder-Log.")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
    }

    private var remindersSection: some View {
        GlassCard(padding: 14, corner: 18) {
            VStack(alignment: .leading, spacing: 10) {
                Text("Bis zu 3 Erinnerungen")
                    .font(.system(size: 14, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                let slots = Binding(
                    get: { contract.reminderMinutesOfDay },
                    set: { contract.reminderMinutesOfDay = $0 }
                )
                ForEach(0..<3, id: \.self) { idx in
                    let value = Binding(
                        get: {
                            let arr = slots.wrappedValue
                            return idx < arr.count ? arr[idx] : (9 + idx * 5) * 60
                        },
                        set: { newVal in
                            var arr = slots.wrappedValue
                            while arr.count <= idx { arr.append((9 + arr.count * 5) * 60) }
                            arr[idx] = newVal
                            slots.wrappedValue = Array(arr.prefix(3))
                        }
                    )
                    TimeWheels.HourMinute(title: "Push \(idx + 1)", totalMinutes: value)
                }
            }
        }
    }

    @ViewBuilder
    private func toggleRule<Content: View>(
        _ title: String,
        isOn: Binding<Bool>,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Toggle(title, isOn: isOn)
                .tint(TimepayTheme.accentCyan)
                .foregroundStyle(.white)
            if isOn.wrappedValue {
                content()
            }
        }
    }
}
