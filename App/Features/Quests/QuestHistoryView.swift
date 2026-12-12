import SwiftUI
import SwiftData

struct QuestHistoryView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @State private var rows: [(dayKey: String, tasks: Int, groups: Int, minutes: Int)] = []

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 12) {
                    if rows.isEmpty {
                        Text("Noch keine Quest-Historie.")
                            .font(.system(size: 15, weight: .medium, design: .rounded))
                            .foregroundStyle(TimepayTheme.textSecondary)
                            .padding(.top, 24)
                    } else {
                        ForEach(rows, id: \.dayKey) { row in
                            GlassCard(padding: 14, corner: 18) {
                                HStack {
                                    VStack(alignment: .leading, spacing: 4) {
                                        Text(prettyDay(row.dayKey))
                                            .font(.system(size: 16, weight: .bold, design: .rounded))
                                            .foregroundStyle(.white)
                                        Text("\(row.tasks) Aufgaben · \(row.groups) Gruppen")
                                            .font(.system(size: 12, weight: .medium, design: .rounded))
                                            .foregroundStyle(TimepayTheme.textSecondary)
                                    }
                                    Spacer()
                                    Text("+\(row.minutes) Min")
                                        .font(.system(size: 15, weight: .bold, design: .rounded))
                                        .foregroundStyle(TimepayTheme.success)
                                }
                            }
                        }
                    }
                }
                .padding(20)
            }
            .background(TimepayTheme.backgroundTop.ignoresSafeArea())
            .navigationTitle("Quest-Historie")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Fertig") { dismiss() }
                        .foregroundStyle(TimepayTheme.accentCyan)
                }
            }
            .onAppear {
                rows = QuestRewardEngine.shared.historyDays(in: modelContext)
            }
        }
        .preferredColorScheme(.dark)
    }

    private func prettyDay(_ key: String) -> String {
        let parts = key.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return key }
        var comps = DateComponents()
        comps.year = parts[0]
        comps.month = parts[1]
        comps.day = parts[2]
        guard let date = Calendar.current.date(from: comps) else { return key }
        return date.formatted(.dateTime.weekday(.wide).day().month(.abbreviated))
    }
}
