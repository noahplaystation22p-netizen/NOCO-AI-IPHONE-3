import SwiftUI
import SwiftData

/// Top-up: activity + typed amount + wait + 2× Face ID.
struct TopUpConfirmSheet: View {
    let amount: Int
    var onDone: (Bool) -> Void

    @Environment(\.modelContext) private var modelContext
    @Query(filter: #Predicate<ActivityDefinition> { $0.isEnabled }, sort: \ActivityDefinition.name)
    private var activities: [ActivityDefinition]

    @State private var selectedId: UUID?
    @State private var customNote = ""
    @State private var confirmedDidIt = false
    @State private var confirmedHonest = false
    @State private var typedAmount = ""
    @State private var readLeft = 5
    @State private var faceStep = 0
    @State private var errorText: String?
    @State private var busy = false

    private var selectedActivity: ActivityDefinition? {
        activities.first { $0.id == selectedId }
    }

    private var note: String {
        if let selectedActivity { return selectedActivity.name }
        return customNote.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var amountMatches: Bool {
        Int(typedAmount.trimmingCharacters(in: .whitespaces)) == amount
    }

    private var canFace: Bool {
        amount > 0
            && confirmedDidIt
            && confirmedHonest
            && !note.isEmpty
            && amountMatches
            && readLeft == 0
            && !busy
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
                            .contentTransition(.numericText())

                        Text("Schwere Bestätigung: Aktivität, Betrag tippen, lesen, zweimal Face ID.")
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
                                            Text(activity.name).foregroundStyle(.white)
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
                                    .onChange(of: customNote) { _, newValue in
                                        if !newValue.isEmpty { selectedId = nil }
                                    }
                            }
                        }

                        GlassCard {
                            VStack(alignment: .leading, spacing: 10) {
                                Text("BETRAG TIPPEN")
                                    .font(.system(size: 11, weight: .bold, design: .rounded))
                                    .tracking(1.2)
                                    .foregroundStyle(TimepayTheme.textSecondary)
                                Text("Schreibe \(amount) zur Bestätigung")
                                    .font(.system(size: 13, weight: .medium, design: .rounded))
                                    .foregroundStyle(TimepayTheme.textSecondary)
                                TextField("\(amount)", text: $typedAmount)
                                    .keyboardType(.numberPad)
                                    .foregroundStyle(.white)
                                    .padding(12)
                                    .background(Color.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 12))
                            }
                        }

                        Toggle(isOn: $confirmedDidIt) {
                            Text("Ich habe das wirklich gemacht")
                                .font(.system(size: 15, weight: .semibold, design: .rounded))
                                .foregroundStyle(.white)
                        }
                        .tint(TimepayTheme.accentCyan)
                        .padding(16)
                        .background(toggleChrome)

                        Toggle(isOn: $confirmedHonest) {
                            Text("Ich will mir das nicht einfach schenken")
                                .font(.system(size: 15, weight: .semibold, design: .rounded))
                                .foregroundStyle(.white)
                        }
                        .tint(TimepayTheme.accentCyan)
                        .padding(16)
                        .background(toggleChrome)

                        if readLeft > 0 {
                            Text("Kurz warten — noch \(readLeft)s")
                                .font(.system(size: 13, weight: .bold, design: .rounded))
                                .foregroundStyle(TimepayTheme.accentCyan)
                                .contentTransition(.numericText())
                        }

                        if let errorText {
                            Text(errorText)
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(TimepayTheme.danger)
                        }

                        Button {
                            Task { await submit() }
                        } label: {
                            Text(faceStep == 0 ? "Face ID 1/2" : "Face ID 2/2 — gutschreiben")
                                .font(.system(size: 17, weight: .bold, design: .rounded))
                                .foregroundStyle(.black)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 16)
                                .background(Color.white, in: Capsule())
                        }
                        .buttonStyle(GlassPrimaryButtonStyle())
                        .disabled(!canFace)
                        .opacity(canFace ? 1 : 0.45)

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
        .onAppear {
            readLeft = 5
            Task { @MainActor in
                for _ in 0..<5 {
                    try? await Task.sleep(nanoseconds: 1_000_000_000)
                    readLeft = max(0, readLeft - 1)
                }
            }
        }
    }

    private var toggleChrome: some View {
        RoundedRectangle(cornerRadius: 18, style: .continuous)
            .fill(.ultraThinMaterial)
            .overlay {
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .strokeBorder(Color.white.opacity(0.14), lineWidth: 1)
            }
    }

    @MainActor
    private func submit() async {
        guard canFace else { return }
        busy = true
        defer { busy = false }
        errorText = nil
        PaymentHaptics.medium()

        let ok1 = await BiometricAuth.authorizePayment()
        guard ok1 else {
            PaymentHaptics.error()
            errorText = "Face ID 1 abgebrochen"
            return
        }
        faceStep = 1
        PaymentHaptics.success()
        try? await Task.sleep(nanoseconds: 650_000_000)

        let ok2 = await BiometricAuth.authorizePayment()
        guard ok2 else {
            PaymentHaptics.error()
            errorText = "Face ID 2 abgebrochen"
            faceStep = 0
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
