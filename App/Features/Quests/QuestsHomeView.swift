import SwiftUI
import SwiftData

struct QuestsHomeView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.winterAtmosphere) private var winterAtmosphere
    @Query(sort: \GoalGroup.sortOrder) private var groups: [GoalGroup]
    @Query(sort: \DailyGoal.sortOrder) private var allGoals: [DailyGoal]
    @AppStorage("timepay.quests.viewMode") private var viewModeRaw = QuestHomeViewMode.groups.rawValue
    @State private var showEditor = false
    @State private var showHistory = false
    @State private var toast = ""
    @State private var toastVisible = false
    @State private var celebrateGroup = false
    @State private var appeared = false

    private var viewMode: QuestHomeViewMode {
        QuestHomeViewMode(rawValue: viewModeRaw) ?? .groups
    }

    private var dayKey: String { QuestDay.key(in: modelContext) }

    private var todayGroups: [GoalGroup] {
        groups.filter { $0.isActive() }
    }

    private var todayGoals: [DailyGoal] {
        let ids = Set(todayGroups.map(\.id))
        return allGoals.filter { ids.contains($0.groupId) && $0.isEnabled }
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 18) {
                header
                if todayGroups.isEmpty {
                    emptyState
                } else if viewMode == .overview {
                    overviewList
                } else {
                    ForEach(todayGroups, id: \.id) { group in
                        groupCard(group)
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 12)
            .padding(.bottom, 88)
        }
        .onAppear {
            appeared = false
            withAnimation(TimepayMotion.soft) { appeared = true }
        }
        .overlay(alignment: .top) {
            if toastVisible {
                Text(toast)
                    .font(.system(size: 13, weight: .semibold, design: .rounded))
                    .foregroundStyle(.black)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .background(TimepayTheme.success.opacity(0.95), in: Capsule())
                    .padding(.top, 8)
                    .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .overlay {
            if celebrateGroup {
                GroupCelebrationBurst()
                    .allowsHitTesting(false)
                    .transition(.opacity)
            }
        }
        .sheet(isPresented: $showEditor) {
            QuestEditorView()
                .presentationDetents([.large])
        }
        .sheet(isPresented: $showHistory) {
            QuestHistoryView()
                .presentationDetents([.medium, .large])
        }
    }

    private var header: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 4) {
                Text(greeting)
                    .font(.system(size: 28, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                Text(viewMode == .overview ? "Große Übersicht · tippen zum Abhaken" : "Deine Ziele für heute")
                    .font(.system(size: 14, weight: .medium, design: .rounded))
                    .foregroundStyle(TimepayTheme.textSecondary)
            }
            Spacer()
            Button {
                PaymentHaptics.light()
                withAnimation(TimepayMotion.snappy) {
                    viewModeRaw = (viewMode == .groups ? QuestHomeViewMode.overview : .groups).rawValue
                }
            } label: {
                Image(systemName: viewMode == .overview ? "rectangle.grid.1x2" : "list.bullet.rectangle")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(TimepayTheme.accentCyan)
                    .frame(width: 36, height: 36)
                    .modifier(LiquidGlassPanel(corner: 18, interactive: true))
            }
            .buttonStyle(.plain)
            .accessibilityLabel(viewMode == .overview ? "Gruppenansicht" : "Große Übersicht")

            Button {
                PaymentHaptics.light()
                showHistory = true
            } label: {
                Image(systemName: "calendar")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(TimepayTheme.accentCyan)
                    .frame(width: 36, height: 36)
                    .modifier(LiquidGlassPanel(corner: 18, interactive: true))
            }
            .buttonStyle(.plain)

            Button {
                PaymentHaptics.light()
                showEditor = true
            } label: {
                Image(systemName: "slider.horizontal.3")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(TimepayTheme.accentCyan)
                    .frame(width: 36, height: 36)
                    .modifier(LiquidGlassPanel(corner: 18, interactive: true))
            }
            .buttonStyle(.plain)
        }
        .opacity(appeared ? 1 : 0)
        .offset(y: appeared ? 0 : 10)
    }

    private var greeting: String {
        if winterAtmosphere { return "Wintergrüße" }
        let hour = Calendar.current.component(.hour, from: Date())
        switch hour {
        case 5..<12: return "Guten Morgen"
        case 12..<18: return "Guten Tag"
        default: return "Guten Abend"
        }
    }

    private var emptyState: some View {
        GlassCard(padding: 20, corner: 24) {
            VStack(alignment: .leading, spacing: 10) {
                Text("Noch keine Quests")
                    .font(.system(size: 18, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                Text("Lege Gruppen und Ziele an — oder nutze Vorlagen im Editor.")
                    .font(.system(size: 14, weight: .medium, design: .rounded))
                    .foregroundStyle(TimepayTheme.textSecondary)
                Button("Quests einrichten") {
                    showEditor = true
                }
                .font(.system(size: 15, weight: .semibold, design: .rounded))
                .foregroundStyle(.black)
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .background(TimepayTheme.accentCyan, in: Capsule())
                .padding(.top, 4)
            }
        }
    }

    // MARK: - Overview (large check rows)

    private var overviewList: some View {
        VStack(spacing: 12) {
            ForEach(todayGoals, id: \.id) { goal in
                let done = QuestRewardEngine.shared.isGoalDone(goal.id, dayKey: dayKey, in: modelContext)
                overviewRow(goal, done: done)
            }
        }
        .opacity(appeared ? 1 : 0)
    }

    private func overviewRow(_ goal: DailyGoal, done: Bool) -> some View {
        Button {
            if done { uncomplete(goal) } else { complete(goal) }
        } label: {
            HStack(spacing: 16) {
                Image(systemName: done ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 34, weight: .semibold))
                    .foregroundStyle(done ? TimepayTheme.success : TimepayTheme.accentCyan)
                    .frame(width: 40)

                VStack(alignment: .leading, spacing: 4) {
                    Text(goal.title)
                        .font(.system(size: 20, weight: .bold, design: .rounded))
                        .foregroundStyle(.white.opacity(done ? 0.5 : 1))
                        .strikethrough(done, color: .white.opacity(0.35))
                    if !goal.detail.isEmpty {
                        Text(goal.detail)
                            .font(.system(size: 13, weight: .medium, design: .rounded))
                            .foregroundStyle(TimepayTheme.textSecondary)
                    } else if let groupTitle = groups.first(where: { $0.id == goal.groupId })?.title {
                        Text(groupTitle)
                            .font(.system(size: 12, weight: .medium, design: .rounded))
                            .foregroundStyle(TimepayTheme.textSecondary)
                    }
                }
                Spacer(minLength: 8)
                Text("+\(goal.rewardMinutes)")
                    .font(.system(size: 16, weight: .bold, design: .rounded))
                    .foregroundStyle(done ? TimepayTheme.success.opacity(0.7) : TimepayTheme.accentCyan)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 18)
            .background {
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .fill(Color.white.opacity(done ? 0.05 : 0.09))
                    .overlay {
                        RoundedRectangle(cornerRadius: 22, style: .continuous)
                            .strokeBorder(Color.white.opacity(0.12), lineWidth: 1)
                    }
            }
        }
        .buttonStyle(GlassPrimaryButtonStyle())
    }

    // MARK: - Groups view

    private func groupCard(_ group: GoalGroup) -> some View {
        let goals = allGoals.filter { $0.groupId == group.id && $0.isEnabled }
        let required = goals.filter { !$0.isOptional }
        let optionals = goals.filter(\.isOptional)
        let engine = QuestRewardEngine.shared
        let doneRequired = required.filter { engine.isGoalDone($0.id, dayKey: dayKey, in: modelContext) }.count
        let doneAny = goals.filter { engine.isGoalDone($0.id, dayKey: dayKey, in: modelContext) }.count
        let groupPaid = engine.isGroupPaid(group.id, dayKey: dayKey, in: modelContext)
        let potential = engine.potentialMinutes(for: group, goals: goals)

        return GlassCard(padding: 16, corner: 24) {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(group.title)
                            .font(.system(size: 18, weight: .bold, design: .rounded))
                            .foregroundStyle(.white)
                        Text(group.rewardModeValue.title)
                            .font(.system(size: 12, weight: .medium, design: .rounded))
                            .foregroundStyle(TimepayTheme.textSecondary)
                    }
                    Spacer()
                    Text("\(potential) Min")
                        .font(.system(size: 13, weight: .bold, design: .rounded))
                        .foregroundStyle(TimepayTheme.accentCyan)
                }

                progressLine(group: group, doneRequired: doneRequired, requiredTotal: required.count, doneAny: doneAny, total: goals.count, paid: groupPaid)

                ForEach(required, id: \.id) { goal in
                    goalRow(goal, done: engine.isGoalDone(goal.id, dayKey: dayKey, in: modelContext))
                }

                if !optionals.isEmpty {
                    Text("Optional")
                        .font(.system(size: 11, weight: .bold, design: .rounded))
                        .tracking(1.0)
                        .foregroundStyle(TimepayTheme.textSecondary)
                        .padding(.top, 4)
                    ForEach(optionals, id: \.id) { goal in
                        goalRow(goal, done: engine.isGoalDone(goal.id, dayKey: dayKey, in: modelContext))
                    }
                }
            }
        }
        .opacity(appeared ? 1 : 0)
        .offset(y: appeared ? 0 : 12)
    }

    private func progressLine(group: GoalGroup, doneRequired: Int, requiredTotal: Int, doneAny: Int, total: Int, paid: Bool) -> some View {
        let label: String
        switch group.rewardModeValue {
        case .perTask:
            label = "\(doneAny) von \(total) erledigt"
        case .allRequired:
            label = paid ? "Gruppe abgeschlossen" : "\(doneRequired) von \(requiredTotal) Pflicht"
        case .minimumCount:
            let need = max(1, min(group.requiredCount, total))
            label = paid ? "Belohnung erhalten" : "\(doneAny) / \(need) für Belohnung"
        }
        return HStack {
            Text(label)
                .font(.system(size: 13, weight: .semibold, design: .rounded))
                .foregroundStyle(paid ? TimepayTheme.success : .white.opacity(0.85))
            Spacer()
            if group.rewardModeValue != .perTask {
                Text(paid ? "+\(group.groupRewardMinutes) ✓" : "+\(group.groupRewardMinutes) Min")
                    .font(.system(size: 12, weight: .bold, design: .rounded))
                    .foregroundStyle(paid ? TimepayTheme.success : TimepayTheme.textSecondary)
            }
        }
    }

    private func goalRow(_ goal: DailyGoal, done: Bool) -> some View {
        Button {
            if done {
                uncomplete(goal)
            } else {
                complete(goal)
            }
        } label: {
            HStack(spacing: 12) {
                Image(systemName: done ? "checkmark.circle.fill" : goal.iconSF)
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(done ? TimepayTheme.success : TimepayTheme.accentCyan)
                    .frame(width: 30)
                VStack(alignment: .leading, spacing: 2) {
                    Text(goal.title)
                        .font(.system(size: 16, weight: .semibold, design: .rounded))
                        .foregroundStyle(.white.opacity(done ? 0.55 : 1))
                        .strikethrough(done, color: .white.opacity(0.35))
                    if !goal.detail.isEmpty {
                        Text(goal.detail)
                            .font(.system(size: 12, weight: .regular, design: .rounded))
                            .foregroundStyle(TimepayTheme.textSecondary)
                    } else if done {
                        Text("Tippen zum Zurücknehmen")
                            .font(.system(size: 11, weight: .medium, design: .rounded))
                            .foregroundStyle(TimepayTheme.textSecondary)
                    }
                }
                Spacer()
                if goal.isOptional || groupMode(for: goal) == .perTask {
                    Text("+\(goal.rewardMinutes)")
                        .font(.system(size: 13, weight: .bold, design: .rounded))
                        .foregroundStyle(done ? TimepayTheme.success.opacity(0.7) : TimepayTheme.accentCyan)
                } else {
                    Text(done ? "Fertig" : "Offen")
                        .font(.system(size: 12, weight: .semibold, design: .rounded))
                        .foregroundStyle(done ? TimepayTheme.success : TimepayTheme.textSecondary)
                }
            }
            .padding(.vertical, 12)
            .padding(.horizontal, 12)
            .background {
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(Color.white.opacity(done ? 0.04 : 0.07))
            }
        }
        .buttonStyle(GlassPrimaryButtonStyle())
    }

    private func groupMode(for goal: DailyGoal) -> GoalRewardMode {
        groups.first(where: { $0.id == goal.groupId })?.rewardModeValue ?? .perTask
    }

    private func complete(_ goal: DailyGoal) {
        PaymentHaptics.medium()
        Task {
            let ok = await BiometricAuth.authorizeSensitive(
                reason: "Quest „\(goal.title)“ als erledigt bestätigen"
            )
            await MainActor.run {
                guard ok else {
                    PaymentHaptics.error()
                    flash("\(BiometricAuth.biometryLabel) abgebrochen")
                    return
                }
                let result = QuestRewardEngine.shared.completeGoal(goal, in: modelContext)
                if result.success {
                    PaymentHaptics.success()
                    flash(result.message)
                    if result.groupJustCompleted {
                        withAnimation(TimepayMotion.soft) { celebrateGroup = true }
                        DispatchQueue.main.asyncAfter(deadline: .now() + 1.6) {
                            withAnimation { celebrateGroup = false }
                        }
                    }
                } else {
                    PaymentHaptics.error()
                    flash(result.message)
                }
            }
        }
    }

    private func uncomplete(_ goal: DailyGoal) {
        PaymentHaptics.warning()
        let result = QuestRewardEngine.shared.uncompleteGoal(goal, in: modelContext)
        if result.success {
            PaymentHaptics.soft()
            flash(result.message)
        } else {
            PaymentHaptics.error()
            flash(result.message)
        }
    }

    private func flash(_ message: String) {
        toast = message
        withAnimation(TimepayMotion.snappy) { toastVisible = true }
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
            withAnimation { toastVisible = false }
        }
    }
}

private enum QuestHomeViewMode: String {
    case groups
    case overview
}

private struct GroupCelebrationBurst: View {
    @State private var expand = false

    var body: some View {
        ZStack {
            Circle()
                .strokeBorder(TimepayTheme.success.opacity(0.5), lineWidth: 3)
                .frame(width: 120, height: 120)
                .scaleEffect(expand ? 2.4 : 0.4)
                .opacity(expand ? 0 : 1)
            Text("Gruppe geschafft")
                .font(.system(size: 16, weight: .bold, design: .rounded))
                .foregroundStyle(.white)
                .padding(.horizontal, 18)
                .padding(.vertical, 12)
                .background(.ultraThinMaterial, in: Capsule())
                .scaleEffect(expand ? 1 : 0.85)
        }
        .onAppear {
            withAnimation(.easeOut(duration: 1.1)) { expand = true }
        }
    }
}
