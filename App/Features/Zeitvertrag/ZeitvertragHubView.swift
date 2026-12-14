import SwiftUI
import SwiftData

struct ZeitvertragHubView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @State private var editorContract: Zeitvertrag?
    @State private var editorDays = 7
    @State private var toast = ""
    @State private var tick = Date()

    private var active: Zeitvertrag? { ZeitvertragService.activeContract(in: modelContext) }
    private var penalty: Zeitvertrag? { ZeitvertragService.openPenaltyContract(in: modelContext) }
    private var history: [Zeitvertrag] {
        ZeitvertragService.recentContracts(in: modelContext).filter { $0.status != .draft && $0.status != .active }
    }

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 18) {
                    Text("Schließe mit dir selbst Regeln für eine feste Zeit. Einhalten bringt Belohnung — Bruch kostet Strafe.")
                        .font(.system(size: 14, weight: .medium, design: .rounded))
                        .foregroundStyle(TimepayTheme.textSecondary)

                    if let p = penalty, p.penaltyOwed > 0 {
                        GlassCard(padding: 14, corner: 18) {
                            VStack(alignment: .leading, spacing: 8) {
                                Label("Offene Strafe", systemImage: "exclamationmark.triangle.fill")
                                    .font(.system(size: 16, weight: .bold, design: .rounded))
                                    .foregroundStyle(Color.orange)
                                Text("\(p.penaltyOwed) Min — wird automatisch abgebucht (mind. 5 Min bleiben).")
                                    .font(.system(size: 13, weight: .medium, design: .rounded))
                                    .foregroundStyle(TimepayTheme.textSecondary)
                                Button {
                                    let taken = ZeitvertragService.processPenalty(in: modelContext)
                                    toast = taken > 0 ? "−\(taken) Min Strafe" : "Kein Guthaben über der Reserve"
                                    PaymentHaptics.medium()
                                } label: {
                                    Text("Jetzt tilgen soweit möglich")
                                        .font(.system(size: 15, weight: .bold, design: .rounded))
                                        .foregroundStyle(.black)
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 12)
                                        .background(TimepayTheme.accentCyan, in: Capsule())
                                }
                                .buttonStyle(GlassPrimaryButtonStyle())
                            }
                        }
                    }

                    if let c = active {
                        activeCard(c)
                    } else {
                        templates
                    }

                    if !history.isEmpty {
                        Text("Vergangene Verträge")
                            .font(.system(size: 13, weight: .bold, design: .rounded))
                            .foregroundStyle(TimepayTheme.textSecondary)
                        ForEach(history, id: \.id) { item in
                            historyRow(item)
                        }
                    }

                    if !toast.isEmpty {
                        Text(toast)
                            .font(.system(size: 13, weight: .semibold, design: .rounded))
                            .foregroundStyle(TimepayTheme.success)
                    }
                }
                .padding(20)
            }
            .background(TimepayTheme.backgroundTop.ignoresSafeArea())
            .navigationTitle("Zeitverträge")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Fertig") { dismiss() }
                        .foregroundStyle(TimepayTheme.accentCyan)
                }
            }
            .sheet(item: $editorContract, onDismiss: {
                // Drop abandoned drafts so they don't clutter SwiftData.
                let drafts = ((try? modelContext.fetch(FetchDescriptor<Zeitvertrag>())) ?? [])
                    .filter { $0.status == .draft }
                for draft in drafts { modelContext.delete(draft) }
                try? modelContext.save()
            }) { contract in
                ZeitvertragEditorView(contract: contract, days: $editorDays) { ok, message in
                    editorContract = nil
                    toast = message
                    if ok { PaymentHaptics.success() } else if !message.isEmpty { PaymentHaptics.error() }
                }
                .presentationDetents([.large])
            }
            .onReceive(Timer.publish(every: 1, on: .main, in: .common).autoconnect()) { date in
                tick = date
                _ = ZeitvertragService.settleIfExpired(in: modelContext)
            }
            .onAppear {
                ZeitvertragService.processOnLaunch(in: modelContext)
            }
        }
        .preferredColorScheme(.dark)
    }

    private func activeCard(_ c: Zeitvertrag) -> some View {
        let _ = tick
        return GlassCard(padding: 16, corner: 22) {
            VStack(alignment: .leading, spacing: 12) {
                Label(c.title, systemImage: "doc.text.fill")
                    .font(.system(size: 18, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                Text("Noch \(PaymentService.lockLabel(c.remainingSeconds))")
                    .font(.system(size: 22, weight: .bold, design: .rounded))
                    .foregroundStyle(TimepayTheme.accentCyan)
                    .monospacedDigit()
                if let end = c.endDate {
                    Text("bis \(end.formatted(date: .abbreviated, time: .shortened)) · Signiert: \(c.signedName)")
                        .font(.system(size: 12, weight: .medium, design: .rounded))
                        .foregroundStyle(TimepayTheme.textSecondary)
                }
                dutyStatus(c)
                Text("Belohnung \(c.rewardMinutes) Min · Strafe \(c.penaltyMinutes) Min")
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                    .foregroundStyle(TimepayTheme.textSecondary)

                Button(role: .destructive) {
                    let r = ZeitvertragService.cancel(in: modelContext)
                    toast = r.message
                    PaymentHaptics.warning()
                } label: {
                    Text("Vertrag kündigen (Strafe)")
                        .font(.system(size: 15, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(TimepayTheme.danger.opacity(0.85), in: Capsule())
                }
                .buttonStyle(GlassPrimaryButtonStyle())
            }
        }
    }

    private func dutyStatus(_ c: Zeitvertrag) -> some View {
        let day = QuestDay.key(in: modelContext)
        let met = ZeitvertragService.dailyDutiesMet(c, dayKey: day, in: modelContext)
        let soft = ZeitvertragService.isContractStartDay(c, dayKey: day, in: modelContext)
        return VStack(alignment: .leading, spacing: 4) {
            HStack {
                Image(systemName: met ? "checkmark.circle.fill" : "circle")
                    .foregroundStyle(met ? TimepayTheme.success : TimepayTheme.textSecondary)
                Text(met ? "Heutige Pflichten ok" : "Heutige Pflichten noch offen")
                    .font(.system(size: 13, weight: .semibold, design: .rounded))
                    .foregroundStyle(.white)
            }
            if soft {
                Text("Erster Tag: Pflichten nur halb so streng")
                    .font(.system(size: 11, weight: .medium, design: .rounded))
                    .foregroundStyle(TimepayTheme.accentCyan)
            }
        }
    }

    private var templates: some View {
        VStack(alignment: .leading, spacing: 12) {
            let startGate = ZeitvertragService.canStartNewContract(in: modelContext)
            if !startGate.ok {
                Text(startGate.message)
                    .font(.system(size: 13, weight: .semibold, design: .rounded))
                    .foregroundStyle(Color.orange)
            }
            Text("Vorlage wählen")
                .font(.system(size: 13, weight: .bold, design: .rounded))
                .foregroundStyle(TimepayTheme.textSecondary)
            ForEach(ZeitvertragTemplate.allCases) { template in
                Button {
                    begin(template)
                } label: {
                    settingsLikeRow(icon: template.icon, title: template.title, subtitle: template.subtitle)
                }
                .buttonStyle(.plain)
                .disabled(!startGate.ok)
                .opacity(startGate.ok ? 1 : 0.45)
            }
        }
    }

    private func begin(_ template: ZeitvertragTemplate) {
        let c = Zeitvertrag(title: template.title, templateId: template.rawValue)
        ZeitvertragService.applyTemplate(template, to: c)
        modelContext.insert(c)
        try? modelContext.save()
        editorDays = template.defaultDays
        editorContract = c
        PaymentHaptics.soft()
    }

    private func historyRow(_ item: Zeitvertrag) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(item.title)
                    .font(.system(size: 14, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                Text(item.statusRaw.uppercased())
                    .font(.system(size: 11, weight: .semibold, design: .rounded))
                    .foregroundStyle(TimepayTheme.textSecondary)
            }
            Spacer()
            if item.penaltyOwed > 0 {
                Text("−\(item.penaltyOwed)")
                    .foregroundStyle(TimepayTheme.danger)
            } else if item.status == .completed {
                Text("+\(item.rewardMinutes)")
                    .foregroundStyle(TimepayTheme.success)
            }
        }
        .padding(12)
        .background(Color.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private func settingsLikeRow(icon: String, title: String, subtitle: String) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .foregroundStyle(TimepayTheme.accentCyan)
                .frame(width: 28)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 15, weight: .semibold, design: .rounded))
                    .foregroundStyle(.white)
                Text(subtitle)
                    .font(.system(size: 12, weight: .medium, design: .rounded))
                    .foregroundStyle(TimepayTheme.textSecondary)
            }
            Spacer()
            Image(systemName: "chevron.right")
                .foregroundStyle(TimepayTheme.textSecondary)
        }
        .padding(14)
        .background(Color.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
}

extension Zeitvertrag: Identifiable {}
