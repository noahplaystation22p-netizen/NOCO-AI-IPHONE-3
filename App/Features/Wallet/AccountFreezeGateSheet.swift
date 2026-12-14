import SwiftUI
import SwiftData

/// Multi-step warnings + Face ID before starting an irreversible account freeze.
struct AccountFreezeGateSheet: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    var onStarted: () -> Void

    @State private var reason = ""
    @State private var unit: FreezeUnit = .hours
    @State private var amount = 1
    @State private var step = 0
    @State private var readLeft = 4
    @State private var busy = false
    @State private var error = ""
    @State private var confirmChecks = [false, false, false]

    private var durationSeconds: Int {
        max(60, amount * unit.seconds)
    }

    private var durationLabel: String {
        PaymentService.lockLabel(durationSeconds)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(title)
                .font(.system(size: 22, weight: .bold, design: .rounded))
                .foregroundStyle(.white)

            Group {
                switch step {
                case 0: setupStep
                case 1: warningStep
                case 2: finalStep
                default: EmptyView()
                }
            }

            if !error.isEmpty {
                Text(error)
                    .font(.system(size: 13, weight: .semibold, design: .rounded))
                    .foregroundStyle(TimepayTheme.danger)
            }

            Spacer(minLength: 8)

            Button { advance() } label: {
                Text(buttonTitle)
                    .font(.system(size: 16, weight: .bold, design: .rounded))
                    .foregroundStyle(.black)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .background(canAdvance ? TimepayTheme.accentCyan : Color.white.opacity(0.25), in: Capsule())
            }
            .buttonStyle(GlassPrimaryButtonStyle())
            .disabled(!canAdvance || busy)

            Button("Abbrechen") { dismiss() }
                .font(.system(size: 14, weight: .semibold, design: .rounded))
                .foregroundStyle(TimepayTheme.textSecondary)
                .frame(maxWidth: .infinity)
                .disabled(busy)
        }
        .padding(22)
        .background(TimepayTheme.backgroundTop.ignoresSafeArea())
        .preferredColorScheme(.dark)
        .onAppear { tickRead() }
        .onChange(of: step) { _, _ in
            if step == 1 {
                readLeft = 4
                tickRead()
            }
        }
    }

    private var title: String {
        switch step {
        case 0: return "Konto einfrieren"
        case 1: return "Das ist endgültig"
        default: return "Letzte Bestätigung"
        }
    }

    private var buttonTitle: String {
        switch step {
        case 0: return "Weiter"
        case 1: return readLeft > 0 ? "Bitte lesen … \(readLeft)s" : "Ich verstehe die Folgen"
        default: return "Mit \(BiometricAuth.biometryLabel) einfrieren"
        }
    }

    private var canAdvance: Bool {
        if busy { return false }
        switch step {
        case 0:
            return !reason.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && amount >= 1
        case 1:
            return readLeft == 0 && confirmChecks.allSatisfy(\.self)
        default:
            return true
        }
    }

    private var setupStep: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Warum frierst du ein?")
                .font(.system(size: 14, weight: .semibold, design: .rounded))
                .foregroundStyle(TimepayTheme.textSecondary)
            TextField("z. B. Lernen, Gespräch, Fokus", text: $reason)
                .textFieldStyle(.plain)
                .padding(12)
                .background(Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                .foregroundStyle(.white)

            Picker("Einheit", selection: $unit) {
                ForEach(FreezeUnit.allCases) { u in
                    Text(u.title).tag(u)
                }
            }
            .pickerStyle(.segmented)

            TimeWheels.IntWheel(
                title: "Dauer",
                value: $amount,
                range: 1...unit.maxAmount,
                unit: unit.title
            )
            .onChange(of: unit) { _, _ in
                amount = min(amount, unit.maxAmount)
            }

            Text("Dauer: \(durationLabel)")
                .font(.system(size: 13, weight: .medium, design: .rounded))
                .foregroundStyle(TimepayTheme.accentCyan)

            freezeBonusHint(forSeconds: durationSeconds)

            if durationSeconds <= 4 * 3600 {
                Text("Live Activity zeigt den Countdown auf dem Sperrbildschirm.")
                    .font(.system(size: 12, weight: .medium, design: .rounded))
                    .foregroundStyle(TimepayTheme.textSecondary)
            } else {
                Text("Ab über 4 Stunden: kein Live Activity — nur in der App sichtbar.")
                    .font(.system(size: 12, weight: .medium, design: .rounded))
                    .foregroundStyle(TimepayTheme.textSecondary)
            }
        }
    }

    private var warningStep: some View {
        VStack(alignment: .leading, spacing: 12) {
            warningRow(0, "Keine Zahlungen und kein App-Unlock für \(durationLabel).")
            warningRow(1, "Du kannst den Freeze nicht abbrechen — auch nicht mit Face ID.")
            warningRow(2, freezeBonusWarningText)
        }
    }

    private var finalStep: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Du frierst dein Konto jetzt für \(durationLabel) ein.")
                .font(.system(size: 15, weight: .semibold, design: .rounded))
                .foregroundStyle(.white)
            Text("Nur in TIMEPAY gesperrt: keine Zahlung, kein Unlock. Es wird kein Sperr-Kurzbefehl ausgelöst — der System-Zustand der Apps bleibt unverändert.")
                .font(.system(size: 13, weight: .medium, design: .rounded))
                .foregroundStyle(TimepayTheme.textSecondary)
            freezeBonusHint(forSeconds: durationSeconds)
        }
    }

    private var freezeBonusWarningText: String {
        let bonus = previewFreezeBonus(forSeconds: durationSeconds)
        if bonus > 0 {
            return "Nach Abschluss: bis +\(bonus) Min Freeze Bonus (10 %, max. \(FreezeBonus.maxMinutesPerDay) Min pro Tag)."
        }
        return "Freeze Bonus: 10 % der Dauer, max. \(FreezeBonus.maxMinutesPerDay) Min/Tag — mind. ~\(FreezeBonus.minimumDurationForAnyBonusMinutes) Min oder Tageslimit schon voll."
    }

    @ViewBuilder
    private func freezeBonusHint(forSeconds seconds: Int) -> some View {
        let bonus = previewFreezeBonus(forSeconds: seconds)
        if bonus > 0 {
            Text("Freeze Bonus nach Abschluss: bis +\(bonus) Min (10 %, max. \(FreezeBonus.maxMinutesPerDay)/Tag)")
                .font(.system(size: 13, weight: .semibold, design: .rounded))
                .foregroundStyle(TimepayTheme.success)
        } else {
            Text("Noch kein Bonus — 10 % abrunden braucht mind. ~\(FreezeBonus.minimumDurationForAnyBonusMinutes) Min, und max. \(FreezeBonus.maxMinutesPerDay) Min/Tag.")
                .font(.system(size: 12, weight: .medium, design: .rounded))
                .foregroundStyle(TimepayTheme.textSecondary)
        }
    }

    private func previewFreezeBonus(forSeconds seconds: Int) -> Int {
        let now = Date().timeIntervalSince1970
        let ledger = PaymentService.shared.settings(in: modelContext).freezeBonusDayLedgerCSV
        return FreezeBonus.minutes(
            startedAtUnix: now,
            untilUnix: now + Double(max(0, seconds)),
            alreadyCreditedByDay: FreezeBonus.parseDayLedger(ledger)
        ).total
    }

    private func warningRow(_ index: Int, _ text: String) -> some View {
        Button {
            confirmChecks[index].toggle()
            PaymentHaptics.soft()
        } label: {
            HStack(alignment: .top, spacing: 12) {
                MorphingSymbol(
                    systemName: confirmChecks[index] ? "checkmark.circle.fill" : "circle",
                    size: 22,
                    tint: confirmChecks[index] ? TimepayTheme.success : TimepayTheme.textSecondary
                )
                .animation(TimepayMotion.snappy, value: confirmChecks[index])
                Text(text)
                    .font(.system(size: 14, weight: .medium, design: .rounded))
                    .foregroundStyle(.white)
                    .multilineTextAlignment(.leading)
            }
        }
        .buttonStyle(.plain)
    }

    private func tickRead() {
        guard step == 1, readLeft > 0 else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1) {
            guard step == 1 else { return }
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
            let ok = await BiometricAuth.authorizeSensitive(
                reason: "Konto für \(durationLabel) einfrieren"
            )
            await MainActor.run {
                guard ok else {
                    busy = false
                    error = "\(BiometricAuth.biometryLabel) fehlgeschlagen"
                    PaymentHaptics.error()
                    return
                }
                let result = PaymentService.shared.startAccountFreeze(
                    reason: reason,
                    durationSeconds: durationSeconds,
                    in: modelContext
                )
                busy = false
                if result.ok {
                    PaymentHaptics.success()
                    onStarted()
                    dismiss()
                } else {
                    error = result.message
                    PaymentHaptics.error()
                }
            }
        }
    }
}

private enum FreezeUnit: String, CaseIterable, Identifiable {
    case minutes, hours, days
    var id: String { rawValue }
    var title: String {
        switch self {
        case .minutes: return "Minuten"
        case .hours: return "Stunden"
        case .days: return "Tage"
        }
    }
    var seconds: Int {
        switch self {
        case .minutes: return 60
        case .hours: return 3600
        case .days: return 86400
        }
    }
    var maxAmount: Int {
        switch self {
        case .minutes: return 180
        case .hours: return 72
        case .days: return 14
        }
    }
}
