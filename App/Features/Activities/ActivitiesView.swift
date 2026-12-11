import SwiftUI
import SwiftData

struct ActivitiesView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \ActivityDefinition.createdAt) private var activities: [ActivityDefinition]
    @State private var newName = ""
    @State private var newReward = 10

    var body: some View {
        NavigationStack {
            ZStack {
                TimepayTheme.backgroundGradient.ignoresSafeArea()
                List {
                    Section("Neue Aktivität") {
                        TextField("Name", text: $newName)
                        Stepper("Belohnung: \(newReward) Min", value: $newReward, in: 5...120, step: 5)
                        Button("Hinzufügen") {
                            guard !newName.trimmingCharacters(in: .whitespaces).isEmpty else { return }
                            modelContext.insert(ActivityDefinition(name: newName, rewardMinutes: newReward))
                            try? modelContext.save()
                            newName = ""
                        }
                    }

                    Section("Aktivitäten") {
                        ForEach(activities, id: \.id) { activity in
                            HStack {
                                VStack(alignment: .leading) {
                                    Text(activity.name)
                                    Text("+\(activity.rewardMinutes) Min")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                                Button("Erledigt") {
                                    _ = PaymentService.shared.credit(
                                        amountMinutes: activity.rewardMinutes,
                                        note: "Aktivität: \(activity.name)",
                                        in: modelContext
                                    )
                                }
                                .buttonStyle(.borderedProminent)
                            }
                        }
                        .onDelete { indexSet in
                            for index in indexSet {
                                modelContext.delete(activities[index])
                            }
                            try? modelContext.save()
                        }
                    }
                }
                .scrollContentBackground(.hidden)
                .navigationTitle("Aktivitäten")
            }
        }
    }
}
