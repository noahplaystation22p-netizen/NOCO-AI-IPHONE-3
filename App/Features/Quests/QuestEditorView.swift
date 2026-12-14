import SwiftUI
import SwiftData

struct QuestEditorView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \GoalGroup.sortOrder) private var groups: [GoalGroup]
    @Query(sort: \DailyGoal.sortOrder) private var allGoals: [DailyGoal]

    @State private var draftGroup: GoalGroup?
    @State private var draftGoal: DailyGoal?
    @State private var showTemplates = false
    @State private var deleteGroupPending: GoalGroup?
    @State private var deleteGoalPending: DailyGoal?

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 16) {
                    potentialBanner

                    Text("Tippe eine Gruppe oder Quest zum Bearbeiten.")
                        .font(.system(size: 13, weight: .medium, design: .rounded))
                        .foregroundStyle(TimepayTheme.textSecondary)

                    ForEach(groups, id: \.id) { group in
                        groupSection(group)
                    }

                    Button {
                        addGroup()
                    } label: {
                        Label("Gruppe hinzufügen", systemImage: "plus.circle.fill")
                            .font(.system(size: 15, weight: .semibold, design: .rounded))
                            .foregroundStyle(TimepayTheme.accentCyan)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                            .background(Color.white.opacity(0.06), in: Capsule())
                    }
                    .buttonStyle(.plain)

                    Button {
                        showTemplates = true
                    } label: {
                        Label("Fertige Vorlage", systemImage: "square.stack.3d.up.fill")
                            .font(.system(size: 14, weight: .semibold, design: .rounded))
                            .foregroundStyle(.white.opacity(0.85))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                    }
                    .buttonStyle(.plain)
                }
                .padding(20)
            }
            .background(TimepayTheme.backgroundTop.ignoresSafeArea())
            .navigationTitle("Quests bearbeiten")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Fertig") { dismiss() }
                        .foregroundStyle(TimepayTheme.accentCyan)
                }
            }
            .sheet(item: $draftGroup) { group in
                GroupEditSheet(group: group, onSave: {
                    commitLocalQuestChange()
                }, onDelete: {
                    draftGroup = nil
                    deleteGroupPending = group
                })
            }
            .sheet(item: $draftGoal) { goal in
                GoalEditSheet(goal: goal, onSave: {
                    commitLocalQuestChange()
                }, onDelete: {
                    draftGoal = nil
                    deleteGoalPending = goal
                })
            }
            .confirmationDialog(
                "Gruppe löschen?",
                isPresented: Binding(
                    get: { deleteGroupPending != nil },
                    set: { if !$0 { deleteGroupPending = nil } }
                ),
                titleVisibility: .visible
            ) {
                Button("Löschen", role: .destructive) {
                    if let group = deleteGroupPending {
                        performDeleteGroup(group)
                    }
                    deleteGroupPending = nil
                }
                Button("Abbrechen", role: .cancel) {
                    deleteGroupPending = nil
                }
            }
            .confirmationDialog(
                "Quest löschen?",
                isPresented: Binding(
                    get: { deleteGoalPending != nil },
                    set: { if !$0 { deleteGoalPending = nil } }
                ),
                titleVisibility: .visible
            ) {
                Button("Löschen", role: .destructive) {
                    if let goal = deleteGoalPending {
                        performDeleteGoal(goal)
                    }
                    deleteGoalPending = nil
                }
                Button("Abbrechen", role: .cancel) {
                    deleteGoalPending = nil
                }
            }
            .confirmationDialog("Vorlage wählen", isPresented: $showTemplates, titleVisibility: .visible) {
                Button("Abendroutine") { insertTemplateEvening() }
                Button("Fokus-Tag") { insertTemplateFocus() }
                Button("Abbrechen", role: .cancel) {}
            }
        }
        .preferredColorScheme(.dark)
    }

    private var potentialBanner: some View {
        let total = groups.filter(\.isEnabled).reduce(0) { sum, g in
            let goals = allGoals.filter { $0.groupId == g.id && $0.isEnabled }
            return sum + QuestRewardEngine.shared.potentialMinutes(for: g, goals: goals)
        }
        return GlassCard(padding: 14, corner: 18) {
            HStack {
                Text("Heute verdienbar")
                    .font(.system(size: 14, weight: .semibold, design: .rounded))
                    .foregroundStyle(TimepayTheme.textSecondary)
                Spacer()
                Text("\(total) Min")
                    .font(.system(size: 20, weight: .bold, design: .rounded))
                    .foregroundStyle(TimepayTheme.accentCyan)
                    .contentTransition(.numericText())
            }
        }
    }

    private func groupSection(_ group: GoalGroup) -> some View {
        let goals = allGoals.filter { $0.groupId == group.id }
        return GlassCard(padding: 14, corner: 20) {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(group.title)
                            .font(.system(size: 17, weight: .bold, design: .rounded))
                            .foregroundStyle(.white)
                        Text("\(group.rewardModeValue.title) · \(goals.count) Quests")
                            .font(.system(size: 12, weight: .medium, design: .rounded))
                            .foregroundStyle(TimepayTheme.textSecondary)
                    }
                    Spacer()
                    Button {
                        draftGroup = group
                    } label: {
                        Image(systemName: "pencil")
                            .foregroundStyle(TimepayTheme.accentCyan)
                    }
                    .buttonStyle(.plain)
                }

                ForEach(goals, id: \.id) { goal in
                    Button {
                        draftGoal = goal
                    } label: {
                        HStack {
                            Image(systemName: goal.iconSF)
                                .foregroundStyle(TimepayTheme.accentCyan)
                                .frame(width: 22)
                            Text(goal.title)
                                .foregroundStyle(.white)
                            if goal.isPaymentGate {
                                Text("Unbedingt")
                                    .font(.system(size: 10, weight: .bold, design: .rounded))
                                    .foregroundStyle(.black)
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 2)
                                    .background(Color.orange.opacity(0.9), in: Capsule())
                            }
                            if goal.isOptional {
                                Text("Optional")
                                    .font(.system(size: 10, weight: .bold, design: .rounded))
                                    .foregroundStyle(TimepayTheme.textSecondary)
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 2)
                                    .background(Color.white.opacity(0.08), in: Capsule())
                            }
                            if !goal.reminderMinutesOfDay.isEmpty {
                                Image(systemName: "bell.fill")
                                    .font(.system(size: 10, weight: .bold))
                                    .foregroundStyle(TimepayTheme.accentCyan)
                            }
                            Spacer()
                            Text("+\(goal.rewardMinutes)")
                                .foregroundStyle(TimepayTheme.accentCyan)
                        }
                        .font(.system(size: 14, weight: .medium, design: .rounded))
                    }
                    .buttonStyle(.plain)
                }

                Button {
                    addGoal(to: group)
                } label: {
                    Label("Quest hinzufügen", systemImage: "plus")
                        .font(.system(size: 13, weight: .semibold, design: .rounded))
                        .foregroundStyle(TimepayTheme.accentCyan)
                }
                .buttonStyle(.plain)
                .padding(.top, 2)
            }
        }
    }

    private func commitLocalQuestChange() {
        try? modelContext.save()
        TimepayNotifier.rescheduleAllQuestReminders(in: modelContext)
        PaymentHaptics.success()
    }

    private func addGroup() {
        let g = GoalGroup(title: "Neue Gruppe", sortOrder: groups.count)
        modelContext.insert(g)
        try? modelContext.save()
        draftGroup = g
    }

    private func addGoal(to group: GoalGroup) {
        let goal = DailyGoal(groupId: group.id, title: "Neue Quest", sortOrder: allGoals.filter { $0.groupId == group.id }.count)
        modelContext.insert(goal)
        try? modelContext.save()
        draftGoal = goal
    }

    private func performDeleteGroup(_ group: GoalGroup) {
        draftGroup = nil
        for g in allGoals where g.groupId == group.id {
            modelContext.delete(g)
        }
        modelContext.delete(group)
        commitLocalQuestChange()
    }

    private func performDeleteGoal(_ goal: DailyGoal) {
        draftGoal = nil
        modelContext.delete(goal)
        commitLocalQuestChange()
    }

    private func insertTemplateEvening() {
        let g = GoalGroup(title: "Abendroutine", sortOrder: groups.count, rewardMode: .minimumCount, groupRewardMinutes: 15, requiredCount: 2)
        modelContext.insert(g)
        let items: [(String, String, Int, Bool)] = [
            ("Tagesrückblick", "moon.stars.fill", 5, false),
            ("Aufräumen", "sink.fill", 5, false),
            ("Lesen", "book.fill", 8, true)
        ]
        for (i, t) in items.enumerated() {
            modelContext.insert(DailyGoal(groupId: g.id, title: t.0, iconSF: t.1, rewardMinutes: t.2, isOptional: t.3, sortOrder: i))
        }
        try? modelContext.save()
    }

    private func insertTemplateFocus() {
        let g = GoalGroup(title: "Fokus-Tag", sortOrder: groups.count, rewardMode: .perTask, groupRewardMinutes: 0)
        modelContext.insert(g)
        let items = [("Deep Work", "brain.head.profile", 20), ("Sport", "figure.run", 15), ("Kein Social", "iphone.slash", 10)]
        for (i, t) in items.enumerated() {
            modelContext.insert(DailyGoal(groupId: g.id, title: t.0, iconSF: t.1, rewardMinutes: t.2, sortOrder: i))
        }
        try? modelContext.save()
    }
}

// MARK: - Group edit

private struct GroupEditSheet: View {
    @Environment(\.dismiss) private var dismiss
    let group: GoalGroup
    var onSave: () -> Void
    var onDelete: () -> Void

    @State private var title: String = ""
    @State private var mode: GoalRewardMode = .perTask
    @State private var groupReward = 20
    @State private var requiredCount = 3
    @State private var enabled = true
    @State private var weekdays: Int = 127

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Name", text: $title)
                    Toggle("Aktiv", isOn: $enabled)
                } header: {
                    Text("Gruppe")
                }

                Section {
                    Picker("Wie wird belohnt?", selection: $mode) {
                        ForEach(GoalRewardMode.allCases) { m in
                            Text(m.title).tag(m)
                        }
                    }
                    Text(mode.subtitle)
                        .font(.system(size: 13, weight: .medium, design: .rounded))
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)

                    if mode != .perTask {
                        TimeWheels.IntWheel(title: "Gruppenbelohnung", value: $groupReward, range: 1...180, unit: "Min")
                        Text("Diese Minuten kommen einmal dazu, wenn die Bedingung erfüllt ist — nicht pro Quest.")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    } else {
                        Text("Die Minuten stehen bei jeder einzelnen Quest (im Quest-Editor).")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                    if mode == .minimumCount {
                        TimeWheels.IntWheel(title: "Mindestanzahl", value: $requiredCount, range: 1...20, unit: "Quests")
                        Text("Egal welche Quests — sobald \(requiredCount) erledigt sind, gibt’s die Gruppenbelohnung.")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                    if mode == .allRequired {
                        Text("Optionale Quests zählen nicht. Nur Pflicht-Quests müssen fertig sein.")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                } header: {
                    Text("Belohnung erklären")
                }
                Section("An welchen Tagen?") {
                    weekdayToggles
                }
                Section {
                    Button("Speichern", action: save)
                    Button("Gruppe löschen", role: .destructive, action: onDelete)
                }
            }
            .navigationTitle("Gruppe")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Abbrechen") { dismiss() }
                }
            }
            .onAppear {
                title = group.title
                mode = group.rewardModeValue
                groupReward = group.groupRewardMinutes
                requiredCount = group.requiredCount
                enabled = group.isEnabled
                weekdays = group.weekdayMask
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
        let unchanged =
            title == group.title
            && mode == group.rewardModeValue
            && groupReward == group.groupRewardMinutes
            && requiredCount == group.requiredCount
            && enabled == group.isEnabled
            && weekdays == group.weekdayMask
        if unchanged { dismiss(); return }
        group.title = title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? group.title : title
        group.rewardMode = mode.rawValue
        group.groupRewardMinutes = groupReward
        group.requiredCount = requiredCount
        group.isEnabled = enabled
        group.weekdayMask = weekdays
        onSave()
        dismiss()
    }
}

// MARK: - Goal edit

private struct GoalEditSheet: View {
    @Environment(\.dismiss) private var dismiss
    let goal: DailyGoal
    var onSave: () -> Void
    var onDelete: () -> Void

    @State private var title = ""
    @State private var detail = ""
    @State private var icon = "checkmark.circle"
    @State private var minutes = 5.0
    @State private var isOptional = false
    @State private var isPaymentGate = false
    @State private var enabled = true
    @State private var reminders: [Int] = []
    @State private var draftReminder = 12 * 60

    private let icons = ["checkmark.circle", "book.fill", "hands.sparkles.fill", "figure.flexibility", "house.fill", "graduationcap.fill", "figure.run", "moon.stars.fill", "brain.head.profile", "heart.fill"]

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Name der Quest", text: $title)
                    TextField("Was soll erledigt werden? (optional)", text: $detail, axis: .vertical)
                        .lineLimit(2...4)
                    Toggle("Quest ist aktiv", isOn: $enabled)
                } header: {
                    Text("Was ist das?")
                } footer: {
                    Text("Name = Eintrag in der Liste. Beschreibung nur für dich — z. B. „Zähne putzen, 2 Min“.")
                }

                Section {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Belohnung: +\(Int(minutes)) Min")
                            .font(.headline)
                        Slider(value: $minutes, in: 1...60, step: 1)
                        Text("Bei Modus „pro Quest“ bekommst du genau diese Minuten. Bei Gruppenbelohnung dient es als Richtwert.")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                } header: {
                    Text("Belohnung in Minuten")
                }

                Section {
                    questRolePreview
                    Toggle("Optional (zählt nicht für „Alle fertig“)", isOn: $isOptional)
                    Toggle("Unbedingt (ohne Erledigung kein Bezahlen)", isOn: $isPaymentGate)
                } header: {
                    Text("Pflicht & Optionen")
                } footer: {
                    Text("Unbedingt = Pflicht vor Zahlungen. Optional = Gruppe kann trotzdem belohnen. Beides aus = normale Pflicht-Quest der Gruppe.")
                }

                Section {
                    if reminders.isEmpty {
                        Text("Keine Erinnerungen")
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach(reminders, id: \.self) { mins in
                            HStack {
                                Image(systemName: "bell.fill")
                                    .foregroundStyle(TimepayTheme.accentCyan)
                                Text(Self.formatMinutes(mins))
                                    .foregroundStyle(.white)
                                Spacer()
                                Button(role: .destructive) {
                                    reminders.removeAll { $0 == mins }
                                } label: {
                                    Image(systemName: "trash")
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                    TimeWheels.HourMinute(title: "Neue Erinnerung", totalMinutes: $draftReminder)
                    Button("Erinnerung hinzufügen") {
                        let value = draftReminder
                        if !reminders.contains(value) {
                            reminders.append(value)
                            reminders.sort()
                        }
                        PaymentHaptics.soft()
                    }
                    Text("Mehrere Zeiten möglich (z. B. 12:00 und 22:00). Erinnerung kommt nur, wenn die Quest heute noch offen ist.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                } header: {
                    Text("Benachrichtigungen")
                }

                Section("Symbol") {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 5), spacing: 12) {
                        ForEach(icons, id: \.self) { name in
                            Image(systemName: name)
                                .foregroundStyle(icon == name ? TimepayTheme.accentCyan : .white.opacity(0.6))
                                .frame(width: 36, height: 36)
                                .background(Color.white.opacity(icon == name ? 0.14 : 0.06), in: Circle())
                                .onTapGesture { icon = name }
                        }
                    }
                }
                Section {
                    Button("Speichern", action: save)
                    Button("Quest löschen", role: .destructive, action: onDelete)
                }
            }
            .navigationTitle("Quest")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Abbrechen") { dismiss() }
                }
            }
            .onAppear {
                title = goal.title
                detail = goal.detail
                icon = goal.iconSF
                minutes = Double(goal.rewardMinutes)
                isOptional = goal.isOptional
                isPaymentGate = goal.isPaymentGate
                enabled = goal.isEnabled
                reminders = goal.reminderMinutesOfDay
            }
        }
        .preferredColorScheme(.dark)
    }

    private static func formatMinutes(_ total: Int) -> String {
        String(format: "%02d:%02d", total / 60, total % 60)
    }

    private var questRolePreview: some View {
        HStack(spacing: 8) {
            if isPaymentGate {
                Text("Unbedingt")
                    .font(.system(size: 11, weight: .bold, design: .rounded))
                    .foregroundStyle(.black)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Color.orange.opacity(0.95), in: Capsule())
            }
            if isOptional {
                Text("Optional")
                    .font(.system(size: 11, weight: .bold, design: .rounded))
                    .foregroundStyle(TimepayTheme.textSecondary)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Color.white.opacity(0.1), in: Capsule())
            }
            if !isPaymentGate, !isOptional {
                Text("Pflicht")
                    .font(.system(size: 11, weight: .bold, design: .rounded))
                    .foregroundStyle(TimepayTheme.accentCyan)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Color.white.opacity(0.08), in: Capsule())
            }
        }
    }

    private func save() {
        let m = Int(minutes)
        let unchanged =
            title == goal.title
            && detail == goal.detail
            && m == goal.rewardMinutes
            && isOptional == goal.isOptional
            && isPaymentGate == goal.isPaymentGate
            && enabled == goal.isEnabled
            && icon == goal.iconSF
            && reminders == goal.reminderMinutesOfDay
        if unchanged { dismiss(); return }
        goal.title = title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? goal.title : title
        goal.detail = detail
        goal.iconSF = icon
        goal.rewardMinutes = min(60, max(1, m))
        goal.isOptional = isOptional
        goal.isPaymentGate = isPaymentGate
        goal.isEnabled = enabled
        goal.reminderMinutesOfDay = reminders
        onSave()
        dismiss()
    }
}

extension GoalGroup: Identifiable {}
extension DailyGoal: Identifiable {}
