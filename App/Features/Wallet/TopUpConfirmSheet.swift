import SwiftUI
import SwiftData

/// Top-up requires choosing what you did + Face ID — no free minutes.
struct TopUpConfirmSheet: View {
    let amount: Int
    var onDone: (Bool) -> Void

    @Environment(\.modelContext) private var modelContext
    @Query(filter: #Predicate<ActivityDefinition> { $0.isEnabled }, sort: \ActivityDefinition.name)
    private var activities: [ActivityDefinition]

    @State private var selectedId: UUID?
    @State private var customNote = ""
    @State private var confirmedDidIt = false
    @State private var errorText: String?

    private var selectedActivity: ActivityDefinition? {
        activities.first { $0.id == selectedId }
    }

    private var note: String {
        if let selectedActivity {
            return selectedActivity.name
        }
        return customNote.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var canSubmit: Bool {
        amount > 0 && confirmedDidIt && !note.isEmpty
    }

    var body: some View {
        NavigationStack {
            ZStack {
                LiquidGlassBackground()
                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        Text("+\(amount) Minuten")
                            .font(.system(size: 34, weight: .bold, design: .rounded))
                            .foregroundStyle(.white)

                        Text("Bestätige, was du dafür gemacht hast. Ohne Bestätigung + Face ID gibt’s keine Gutschrift.")
                            .font(.system(size: 14, weight: .medium, design: .rounded))
                            .foregroundStyle(TimepayTheme.textSecondary)

                        GlassCard {
                            VStack(alignment: .leading, spacing: 10) {
                                Text("AKTIVITÄT")
                                    .font(.system(size: 11, weight: .bold, design: .rounded))
                                    .tracking(1.2)
                                    .foregroundStyle(TimepayTheme.textSecondary)

                                ForEach(activities, id: \.id) { activity in
                                    Button {
                                        PaymentHaptics.soft()
                                        selectedId = activity.id
                                        customNote = ""
                                    } label: {
                                        HStack {
                                            Text(activity.name)
                                                .foregroundStyle(.white)
                                            Spacer()
                                            Text("+\(activity.rewardMinutes)")
                                                .foregroundStyle(TimepayTheme.accentCyan)
                                            if selectedId == activity.id {
                                                Image(systemName: "checkmark.circle.fill")
                                                    .foregroundStyle(TimepayTheme.success)
                                            }
                                        }
                                        .padding(.vertical, 8)
                                    }
                                    .buttonStyle(.plain)
                                }

                                TextField("Oder eigene Notiz…", text: $customNote)
                                    .foregroundStyle(.white)
                                    .padding(.top, 4)
                                    .onChange(of: customNote) { _, newValue in
                                        if !newValue.isEmpty { selectedId = nil }
                                    }
                            }
                        }

                        Toggle(isOn: $confirmedDidIt) {
                            Text("Ich habe das wirklich gemacht")
                                .font(.system(size: 15, weight: .semibold, design: .rounded))
                                .foregroundStyle(.white)
                        }
                        .tint(TimepayTheme.accentCyan)
                        .padding(16)
                        .background {
                            RoundedRectangle(cornerRadius: 18, style: .continuous)
                                .fill(.ultraThinMaterial)
                                .overlay {
                                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                                        .strokeBorder(Color.white.opacity(0.14), lineWidth: 1)
                                }
                        }

                        if let errorText {
                            Text(errorText)
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(TimepayTheme.danger)
                        }

                        Button {
                            Task { await submit() }
                        } label: {
                            Text("Mit Face ID gutschreiben")
                                .font(.system(size: 17, weight: .bold, design: .rounded))
                                .foregroundStyle(.black)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 16)
                                .background(Color.white, in: Capsule())
                        }
                        .buttonStyle(GlassPrimaryButtonStyle())
                        .disabled(!canSubmit)
                        .opacity(canSubmit ? 1 : 0.45)

                        Button("Abbrechen") { onDone(false) }
                            .font(.system(size: 15, weight: .medium, design: .rounded))
                            .foregroundStyle(TimepayTheme.textSecondary)
                            .frame(maxWidth: .infinity)
                    }
                    .padding(22)
                }
            }
            .toolbar(.hidden, for: .navigationBar)
        }
        .preferredColorScheme(.dark)
    }

    @MainActor
    private func submit() async {
        guard canSubmit else { return }
        PaymentHaptics.medium()
        let ok = await BiometricAuth.authorizePayment()
        guard ok else {
            PaymentHaptics.error()
            errorText = "Face ID abgebrochen"
            return
        }
        _ = PaymentService.shared.credit(
            amountMinutes: amount,
            note: "Aufstockung: \(note)",
            in: modelContext
        )
        PaymentHaptics.success()
        onDone(true)
    }
}
