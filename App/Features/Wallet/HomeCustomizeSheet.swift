import SwiftUI

/// Pick and reorder home widgets.
struct HomeCustomizeSheet: View {
    @Environment(\.dismiss) private var dismiss
    @State private var enabled: [HomeWidgetKind] = HomeLayoutStore.enabledOrdered
    @State private var draftTick = 0

    private var availableToAdd: [HomeWidgetKind] {
        HomeWidgetKind.allCases.filter { !enabled.contains($0) }
    }

    var body: some View {
        ZStack {
            LiquidGlassBackground()
            VStack(spacing: 0) {
                Capsule()
                    .fill(Color.white.opacity(0.28))
                    .frame(width: 40, height: 5)
                    .padding(.top, 10)
                    .padding(.bottom, 12)

                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Home anpassen")
                            .font(.system(size: 24, weight: .bold, design: .rounded))
                            .foregroundStyle(.white)
                        Text("Widgets wählen und per Ziehen sortieren")
                            .font(.system(size: 13, weight: .medium, design: .rounded))
                            .foregroundStyle(TimepayTheme.textSecondary)
                    }
                    Spacer()
                    Button("Fertig") {
                        HomeLayoutStore.enabledOrdered = enabled
                        PaymentHaptics.success()
                        dismiss()
                    }
                    .font(.system(size: 16, weight: .semibold, design: .rounded))
                    .foregroundStyle(TimepayTheme.accentCyan)
                }
                .padding(.horizontal, 22)
                .padding(.bottom, 12)

                List {
                    Section {
                        ForEach(enabled) { kind in
                            row(kind, trailing: "Ziehen")
                        }
                        .onMove(perform: move)
                        .onDelete(perform: delete)
                    } header: {
                        Text("Auf Home")
                            .foregroundStyle(TimepayTheme.textSecondary)
                    } footer: {
                        Text("Session und fälliger Kredit erscheinen bei Bedarf zusätzlich als Hinweis — auch wenn das Widget aus ist.")
                            .font(.system(size: 12, weight: .medium, design: .rounded))
                            .foregroundStyle(TimepayTheme.textSecondary)
                    }

                    if !availableToAdd.isEmpty {
                        Section {
                            ForEach(availableToAdd) { kind in
                                Button {
                                    PaymentHaptics.light()
                                    withAnimation(TimepayMotion.snappy) {
                                        enabled.append(kind)
                                        draftTick += 1
                                    }
                                } label: {
                                    HStack(spacing: 12) {
                                        Image(systemName: kind.systemImage)
                                            .foregroundStyle(TimepayTheme.accentCyan)
                                            .frame(width: 28)
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(kind.title)
                                                .font(.system(size: 16, weight: .semibold, design: .rounded))
                                                .foregroundStyle(.white)
                                            Text(kind.subtitle)
                                                .font(.system(size: 12, weight: .medium, design: .rounded))
                                                .foregroundStyle(TimepayTheme.textSecondary)
                                        }
                                        Spacer()
                                        Image(systemName: "plus.circle.fill")
                                            .foregroundStyle(TimepayTheme.success)
                                    }
                                }
                                .buttonStyle(.plain)
                            }
                        } header: {
                            Text("Hinzufügen")
                                .foregroundStyle(TimepayTheme.textSecondary)
                        }
                    }

                    Section {
                        Button {
                            PaymentHaptics.warning()
                            withAnimation {
                                enabled = HomeWidgetKind.defaultEnabled
                                draftTick += 1
                            }
                        } label: {
                            Text("Standard wiederherstellen")
                                .font(.system(size: 15, weight: .semibold, design: .rounded))
                                .foregroundStyle(TimepayTheme.accentCyan)
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .listStyle(.insetGrouped)
                .scrollContentBackground(.hidden)
                .environment(\.editMode, .constant(.active))
                .id(draftTick)
            }
        }
        .preferredColorScheme(.dark)
        .onDisappear {
            HomeLayoutStore.enabledOrdered = enabled
        }
    }

    private func row(_ kind: HomeWidgetKind, trailing: String) -> some View {
        HStack(spacing: 12) {
            Image(systemName: kind.systemImage)
                .foregroundStyle(TimepayTheme.accentCyan)
                .frame(width: 28)
            VStack(alignment: .leading, spacing: 2) {
                Text(kind.title)
                    .font(.system(size: 16, weight: .semibold, design: .rounded))
                    .foregroundStyle(.white)
                Text(kind.subtitle)
                    .font(.system(size: 12, weight: .medium, design: .rounded))
                    .foregroundStyle(TimepayTheme.textSecondary)
            }
            Spacer()
        }
        .listRowBackground(Color.white.opacity(0.06))
    }

    private func move(from: IndexSet, to: Int) {
        enabled.move(fromOffsets: from, toOffset: to)
        PaymentHaptics.soft()
    }

    private func delete(at offsets: IndexSet) {
        enabled.remove(atOffsets: offsets)
        PaymentHaptics.light()
    }
}
