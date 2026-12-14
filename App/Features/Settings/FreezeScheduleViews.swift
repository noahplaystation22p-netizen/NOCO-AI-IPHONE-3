import SwiftUI
import SwiftData

struct FreezeScheduleListView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \FreezeSchedule.sortOrder) private var schedules: [FreezeSchedule]
    @State private var draft: FreezeSchedule?
    @State private var toast = ""

    private var lockCheck: (ok: Bool, message: String) {
        PaymentAuthorization.assertSettingsEditable(.schedule, in: modelContext)
    }

    private var settingsLocked: Bool { !lockCheck.ok }

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 14) {
                    Text("Automatische Sperrzeiten. Währenddessen keine Auszahlungen — Gehalt & Quests gehen weiter.")
                        .font(.system(size: 13, weight: .medium, design: .rounded))
                        .foregroundStyle(TimepayTheme.textSecondary)

                    if settingsLocked {
                        Text(lockCheck.message)
                            .font(.system(size: 13, weight: .semibold, design: .rounded))
                            .foregroundStyle(TimepayTheme.accentCyan)
                    }

                    if let next = FreezeScheduleEngine.nextFreezeStart(in: modelContext) {
                        GlassCard(padding: 14, corner: 18) {
                            VStack(alignment: .leading, spacing: 4) {
                                Text("Nächstes Einfrieren")
                                    .font(.system(size: 12, weight: .bold, design: .rounded))
                                    .foregroundStyle(TimepayTheme.textSecondary)
                                Text(next.schedule.title)
                                    .font(.system(size: 16, weight: .semibold, design: .rounded))
                                    .foregroundStyle(.white)
                                Text(next.date.formatted(date: .abbreviated, time: .shortened))
                                    .font(.system(size: 13, weight: .medium, design: .rounded))
                                    .foregroundStyle(TimepayTheme.accentCyan)
                            }
                        }
                    }

                    if let active = FreezeScheduleEngine.activeSchedule(in: modelContext) {
                        Text("Jetzt aktiv: \(active.title)")
                            .font(.system(size: 14, weight: .bold, design: .rounded))
                            .foregroundStyle(TimepayTheme.danger)
                    }

                    ForEach(schedules, id: \.id) { schedule in
                        scheduleCard(schedule)
                    }

                    Button {
                        guard !settingsLocked else { toast = lockCheck.message; return }
                        let s = FreezeSchedule(title: "Neuer Zeitplan", sortOrder: schedules.count)
                        modelContext.insert(s)
                        try? modelContext.save()
                        draft = s
                    } label: {
                        Label("Zeitplan hinzufügen", systemImage: "plus.circle.fill")
                            .font(.system(size: 15, weight: .semibold, design: .rounded))
                            .foregroundStyle(TimepayTheme.accentCyan)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                            .background(Color.white.opacity(0.06), in: Capsule())
                    }
                    .buttonStyle(.plain)
                    .disabled(settingsLocked)

                    if !toast.isEmpty {
                        Text(toast).foregroundStyle(TimepayTheme.danger).font(.system(size: 13, weight: .semibold, design: .rounded))
                    }
                }
                .padding(20)
            }
            .background(TimepayTheme.backgroundTop.ignoresSafeArea())
            .navigationTitle("Zeitplan")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Fertig") { dismiss() }
                        .foregroundStyle(TimepayTheme.accentCyan)
                }
            }
            .sheet(item: $draft) { schedule in
                FreezeScheduleEditSheet(schedule: schedule, locked: settingsLocked) {
                    draft = nil
                    rescheduleNotifications()
                }
            }
        }
        .preferredColorScheme(.dark)
        .onAppear { rescheduleNotifications() }
    }

    private func scheduleCard(_ schedule: FreezeSchedule) -> some View {
        Button {
            draft = schedule
        } label: {
            GlassCard(padding: 14, corner: 18) {
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(schedule.title)
                            .font(.system(size: 16, weight: .bold, design: .rounded))
                            .foregroundStyle(.white)
                        Text("\(FreezeScheduleEngine.formatTime(minutes: schedule.startMinutes))–\(FreezeScheduleEngine.formatTime(minutes: schedule.endMinutes)) · \(weekdaySummary(schedule.weekdayMask))")
                            .font(.system(size: 12, weight: .medium, design: .rounded))
                            .foregroundStyle(TimepayTheme.textSecondary)
                    }
                    Spacer()
                    Toggle("", isOn: Binding(
                        get: { schedule.isEnabled },
                        set: { new in
                            guard !settingsLocked else { toast = lockCheck.message; return }
                            schedule.isEnabled = new
                            try? modelContext.save()
                            rescheduleNotifications()
                        }
                    ))
                    .labelsHidden()
                    .tint(TimepayTheme.accentCyan)
                    .disabled(settingsLocked)
                }
            }
        }
        .buttonStyle(.plain)
    }

    private func weekdaySummary(_ mask: Int) -> String {
        let labels = ["So", "Mo", "Di", "Mi", "Do", "Fr", "Sa"]
        let on = (0..<7).compactMap { i in (mask & (1 << i)) != 0 ? labels[i] : nil }
        if on.count == 7 { return "Jeden Tag" }
        return on.joined(separator: "·")
    }

    private func rescheduleNotifications() {
        // Best-effort: next start/end only (iOS limits background scheduling).
        if let next = FreezeScheduleEngine.nextFreezeStart(in: modelContext) {
            let endGuess = Calendar.current.date(
                byAdding: .minute,
                value: max(1, next.schedule.endMinutes - next.schedule.startMinutes),
                to: next.date
            ) ?? next.date.addingTimeInterval(3600)
            TimepayNotifier.scheduleFreezeWindowNotifications(
                title: next.schedule.title,
                start: next.date,
                end: endGuess
            )
        }
    }
}

private struct FreezeScheduleEditSheet: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    let schedule: FreezeSchedule
    var locked: Bool
    var onDone: () -> Void

    @State private var title = ""
    @State private var weekdays = 127
    @State private var start = 8 * 60
    @State private var end = 15 * 60
    @State private var enabled = true

    var body: some View {
        NavigationStack {
            Form {
                Section("Zeitplan") {
                    TextField("Name", text: $title)
                        .disabled(locked)
                    Toggle("Aktiv", isOn: $enabled)
                        .disabled(locked)
                }
                Section("Wochentage") {
                    weekdayToggles
                }
                Section("Uhrzeit") {
                    TimeWheels.HourMinute(title: "Start", totalMinutes: $start)
                        .disabled(locked)
                    TimeWheels.HourMinute(title: "Ende", totalMinutes: $end)
                        .disabled(locked)
                    if end <= start {
                        Text("Endet am nächsten Tag (über Mitternacht).")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }
                if !locked {
                    Section {
                        Button("Speichern", action: save)
                        Button("Löschen", role: .destructive) {
                            modelContext.delete(schedule)
                            try? modelContext.save()
                            onDone()
                            dismiss()
                        }
                    }
                }
            }
            .navigationTitle("Zeitplan")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Schließen") { dismiss() }
                }
            }
            .onAppear {
                title = schedule.title
                weekdays = schedule.weekdayMask
                start = schedule.startMinutes
                end = schedule.endMinutes
                enabled = schedule.isEnabled
            }
        }
        .preferredColorScheme(.dark)
    }

    private var weekdayToggles: some View {
        let labels = ["So", "Mo", "Di", "Mi", "Do", "Fr", "Sa"]
        return HStack {
            ForEach(0..<7, id: \.self) { i in
                let bit = 1 << i
                Button(labels[i]) {
                    guard !locked else { return }
                    if weekdays & bit != 0 { weekdays &= ~bit } else { weekdays |= bit }
                }
                .font(.system(size: 12, weight: .bold, design: .rounded))
                .foregroundStyle(weekdays & bit != 0 ? .black : .white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
                .background(weekdays & bit != 0 ? TimepayTheme.accentCyan : Color.white.opacity(0.1), in: Capsule())
                .buttonStyle(.plain)
            }
        }
    }

    private func save() {
        schedule.title = title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? schedule.title : title
        schedule.weekdayMask = weekdays
        schedule.startMinutes = start
        schedule.endMinutes = end
        schedule.isEnabled = enabled
        try? modelContext.save()
        onDone()
        dismiss()
    }
}

extension FreezeSchedule: Identifiable {}
