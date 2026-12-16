import SwiftUI

/// Individuelle Schwellen für Tageslimit- und Kontostand-Erinnerungen.
struct SmartAlertsSettingsView: View {
    @Environment(\.dismiss) private var dismiss

    @State private var daily = SmartAlertService.dailySlots
    @State private var balance = SmartAlertService.balanceSlots

    var body: some View {
        NavigationStack {
            ZStack {
                LiquidGlassBackground()
                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 18) {
                        Text("Rechtzeitig Bescheid, bevor Limit oder Guthaben leer sind. Jede Schwelle einzeln an/aus und anpassbar.")
                            .font(.system(size: 13, weight: .medium, design: .rounded))
                            .foregroundStyle(TimepayTheme.textSecondary)

                        section(
                            title: "Tageslimit",
                            subtitle: "Wenn vom Tageslimit noch so viele Minuten übrig sind",
                            slots: $daily,
                            onChange: { SmartAlertService.dailySlots = daily }
                        )

                        section(
                            title: "Kontostand",
                            subtitle: "Wenn das Hauptguthaben so tief sinkt (unabhängig vom Limit)",
                            slots: $balance,
                            onChange: { SmartAlertService.balanceSlots = balance }
                        )
                    }
                    .padding(20)
                    .padding(.bottom, 28)
                }
            }
            .navigationTitle("Smarte Erinnerungen")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Fertig") { dismiss() }
                        .foregroundStyle(TimepayTheme.accentCyan)
                }
            }
        }
        .preferredColorScheme(.dark)
    }

    private func section(
        title: String,
        subtitle: String,
        slots: Binding<[SmartAlertService.Slot]>,
        onChange: @escaping () -> Void
    ) -> some View {
        GlassCard(padding: 16, corner: 20) {
            VStack(alignment: .leading, spacing: 14) {
                Text(title)
                    .font(.system(size: 17, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                Text(subtitle)
                    .font(.system(size: 12, weight: .medium, design: .rounded))
                    .foregroundStyle(TimepayTheme.textSecondary)

                ForEach(slots.wrappedValue.indices, id: \.self) { index in
                    slotRow(index: index, slots: slots, onChange: onChange)
                    if index < slots.wrappedValue.count - 1 {
                        Divider().overlay(Color.white.opacity(0.08))
                    }
                }
            }
        }
    }

    private func slotRow(
        index: Int,
        slots: Binding<[SmartAlertService.Slot]>,
        onChange: @escaping () -> Void
    ) -> some View {
        HStack(spacing: 12) {
            Toggle(isOn: Binding(
                get: { slots.wrappedValue[index].enabled },
                set: { on in
                    slots.wrappedValue[index].enabled = on
                    onChange()
                    PaymentHaptics.soft()
                }
            )) {
                EmptyView()
            }
            .labelsHidden()
            .tint(TimepayTheme.accentCyan)

            VStack(alignment: .leading, spacing: 4) {
                Text("Schwelle \(index + 1)")
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                    .foregroundStyle(TimepayTheme.textSecondary)
                Text("\(slots.wrappedValue[index].minutes) Min")
                    .font(.system(size: 16, weight: .bold, design: .rounded).monospacedDigit())
                    .foregroundStyle(.white)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(
                        Capsule()
                            .fill(TimepayTheme.accentCyan.opacity(0.2))
                            .overlay(Capsule().strokeBorder(TimepayTheme.accentCyan.opacity(0.4), lineWidth: 1))
                    )
            }

            Spacer()

            Stepper(
                "",
                value: Binding(
                    get: { slots.wrappedValue[index].minutes },
                    set: { v in
                        slots.wrappedValue[index].minutes = min(120, max(1, v))
                        onChange()
                    }
                ),
                in: 1...120,
                step: 5
            )
            .labelsHidden()
            .tint(TimepayTheme.accentCyan)
            .opacity(slots.wrappedValue[index].enabled ? 1 : 0.35)
            .disabled(!slots.wrappedValue[index].enabled)
        }
    }
}
