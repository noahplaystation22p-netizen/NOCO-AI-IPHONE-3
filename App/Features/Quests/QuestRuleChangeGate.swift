import SwiftUI

/// Face ID + dual confirm before committing quest rule edits.
struct QuestRuleChangeGate: View {
    let summaryLines: [String]
    var onCancel: () -> Void
    var onCommit: () async -> Bool

    @State private var step = 0
    @State private var readLeft = 4
    @State private var busy = false
    @State private var error = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Regeländerung bestätigen")
                .font(.system(size: 22, weight: .bold, design: .rounded))
                .foregroundStyle(.white)

            Text("Bereits verdiente Minuten bleiben. Die neuen Regeln gelten ab jetzt — nicht rückwirkend.")
                .font(.system(size: 13, weight: .medium, design: .rounded))
                .foregroundStyle(TimepayTheme.textSecondary)

            VStack(alignment: .leading, spacing: 8) {
                ForEach(summaryLines, id: \.self) { line in
                    HStack(alignment: .top, spacing: 8) {
                        Image(systemName: "pencil.circle.fill")
                            .foregroundStyle(TimepayTheme.accentCyan)
                        Text(line)
                            .font(.system(size: 14, weight: .medium, design: .rounded))
                            .foregroundStyle(.white)
                    }
                }
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 16, style: .continuous))

            if step == 0 {
                Text(readLeft > 0 ? "Bitte lesen … \(readLeft)s" : "Weiter möglich")
                    .font(.system(size: 13, weight: .semibold, design: .rounded))
                    .foregroundStyle(readLeft > 0 ? TimepayTheme.textSecondary : TimepayTheme.accentCyan)
            }

            if !error.isEmpty {
                Text(error)
                    .font(.system(size: 13, weight: .semibold, design: .rounded))
                    .foregroundStyle(TimepayTheme.danger)
            }

            Spacer(minLength: 8)

            Button {
                advance()
            } label: {
                Text(buttonTitle)
                    .font(.system(size: 16, weight: .bold, design: .rounded))
                    .foregroundStyle(.black)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .background(canAdvance ? TimepayTheme.accentCyan : Color.white.opacity(0.25), in: Capsule())
            }
            .buttonStyle(GlassPrimaryButtonStyle())
            .disabled(!canAdvance || busy)

            Button("Abbrechen", action: onCancel)
                .font(.system(size: 14, weight: .semibold, design: .rounded))
                .foregroundStyle(TimepayTheme.textSecondary)
                .frame(maxWidth: .infinity)
        }
        .padding(22)
        .onAppear { tickRead() }
    }

    private var buttonTitle: String {
        switch step {
        case 0: return "Änderungen verstanden"
        case 1: return "Wirklich speichern"
        default: return "Mit \(BiometricAuth.biometryLabel) bestätigen"
        }
    }

    private var canAdvance: Bool {
        if busy { return false }
        if step == 0 { return readLeft == 0 }
        return true
    }

    private func tickRead() {
        guard readLeft > 0 else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1) {
            readLeft = max(0, readLeft - 1)
            tickRead()
        }
    }

    private func advance() {
        if step < 2 {
            PaymentHaptics.medium()
            step += 1
            return
        }
        busy = true
        Task {
            let okBio = await BiometricAuth.authorizeSensitive(
                reason: "Quest-Regeln mit \(BiometricAuth.biometryLabel) ändern"
            )
            guard okBio else {
                await MainActor.run {
                    error = "\(BiometricAuth.biometryLabel) fehlgeschlagen — nicht gespeichert"
                    busy = false
                    PaymentHaptics.error()
                }
                return
            }
            let ok = await onCommit()
            await MainActor.run {
                busy = false
                if !ok {
                    error = "Speichern fehlgeschlagen"
                    PaymentHaptics.error()
                } else {
                    PaymentHaptics.success()
                }
            }
        }
    }
}
