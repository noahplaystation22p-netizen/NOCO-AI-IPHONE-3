import SwiftUI
import SwiftData

struct GlobalGuardSettingsView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @State private var showActivate = false
    @State private var showDeactivate = false

    private var settings: AppSettings {
        PaymentService.shared.settings(in: modelContext)
    }

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 16) {
                    Text("Schützt alle auszahlungsrelevanten Einstellungen vor impulsiven Änderungen.")
                        .font(.system(size: 13, weight: .medium, design: .rounded))
                        .foregroundStyle(TimepayTheme.textSecondary)

                    GlassCard(padding: 16, corner: 20) {
                        VStack(alignment: .leading, spacing: 10) {
                            HStack {
                                Text("Änderungsschutz für alle Einstellungen")
                                    .font(.system(size: 16, weight: .bold, design: .rounded))
                                    .foregroundStyle(.white)
                                Spacer()
                                Image(systemName: settings.isGlobalGuardActive ? "lock.fill" : "lock.open")
                                    .foregroundStyle(settings.isGlobalGuardActive ? TimepayTheme.accentCyan : TimepayTheme.textSecondary)
                            }
                            if settings.isGlobalGuardActive, let until = settings.globalGuardEndDate {
                                Text("Aktiv bis \(until.formatted(date: .abbreviated, time: .shortened))")
                                    .font(.system(size: 13, weight: .semibold, design: .rounded))
                                    .foregroundStyle(TimepayTheme.accentCyan)
                                Text(timerInterval: Date()...until, countsDown: true)
                                    .font(.system(size: 28, weight: .bold, design: .rounded).monospacedDigit())
                                    .foregroundStyle(.white)
                            } else {
                                Text("Derzeit nicht aktiv")
                                    .font(.system(size: 13, weight: .medium, design: .rounded))
                                    .foregroundStyle(TimepayTheme.textSecondary)
                            }
                        }
                    }

                    Text("Geschützt u. a.: Gehalt, Tageslimit, Zeitpläne, Cooling Period, Payment Cooldown, Freeze-Einstellungen, zahlungsbezogene Kurzbefehle.")
                        .font(.system(size: 12, weight: .medium, design: .rounded))
                        .foregroundStyle(TimepayTheme.textSecondary)

                    Text("Nicht geschützt: Sparkonto, Spenden, Tutorials, Kontostände, Historie, Quest-Anzeige.")
                        .font(.system(size: 12, weight: .medium, design: .rounded))
                        .foregroundStyle(TimepayTheme.textSecondary)

                    if settings.isGlobalGuardActive {
                        Button { showDeactivate = true } label: {
                            Text("Vorzeitig aufheben…")
                                .font(.system(size: 15, weight: .semibold, design: .rounded))
                                .foregroundStyle(TimepayTheme.danger)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 14)
                                .background(Color.white.opacity(0.06), in: Capsule())
                        }
                        .buttonStyle(.plain)
                    } else {
                        Button { showActivate = true } label: {
                            Text("Änderungsschutz aktivieren")
                                .font(.system(size: 16, weight: .bold, design: .rounded))
                                .foregroundStyle(.black)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 14)
                                .background(TimepayTheme.accentCyan, in: Capsule())
                        }
                        .buttonStyle(GlassPrimaryButtonStyle())
                    }
                }
                .padding(20)
            }
            .background(TimepayTheme.backgroundTop.ignoresSafeArea())
            .navigationTitle("Änderungsschutz")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Fertig") { dismiss() }
                        .foregroundStyle(TimepayTheme.accentCyan)
                }
            }
            .sheet(isPresented: $showActivate) {
                GlobalGuardActivateSheet {
                    showActivate = false
                }
                .presentationDetents([.large])
            }
            .sheet(isPresented: $showDeactivate) {
                GlobalGuardDeactivateSheet {
                    showDeactivate = false
                }
                .presentationDetents([.medium, .large])
            }
        }
        .preferredColorScheme(.dark)
        .onAppear {
            if settings.clearGlobalGuardIfExpired() { try? modelContext.save() }
        }
    }
}

struct GlobalGuardActivateSheet: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    var onDone: () -> Void

    @State private var unit: GuardUnit = .hours
    @State private var amount = 24
    @State private var step = 0
    @State private var readLeft = 10
    @State private var busy = false
    @State private var error = ""
    @State private var confirmed = false

    private var durationSeconds: Int { max(30, amount * unit.seconds) }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(stepTitle)
                .font(.system(size: 22, weight: .bold, design: .rounded))
                .foregroundStyle(.white)

            Group {
                switch step {
                case 0:
                    Picker("Einheit", selection: $unit) {
                        ForEach(GuardUnit.allCases) { u in Text(u.title).tag(u) }
                    }
                    .pickerStyle(.segmented)
                    .onChange(of: unit) { _, _ in
                        amount = min(amount, unit.max)
                    }
                    TimeWheels.IntWheel(title: "Dauer", value: $amount, range: 1...unit.max, unit: unit.title)
                    Text("Gesamt: \(PaymentService.lockLabel(durationSeconds))")
                        .foregroundStyle(TimepayTheme.accentCyan)
                case 1:
                    VStack(alignment: .leading, spacing: 8) {
                        bullet("Gehalt & Tageslimit")
                        bullet("Zeitpläne, Cooling Period, Payment Cooldown")
                        bullet("Freeze- und zahlungsbezogene Shortcut-Einstellungen")
                    }
                case 2:
                    Text("Während \(PaymentService.lockLabel(durationSeconds)) kannst du diese Regeln nicht ändern — auch nicht impulsiv.")
                        .foregroundStyle(.white)
                    Toggle("Ich verstehe die Folgen", isOn: $confirmed)
                        .tint(TimepayTheme.accentCyan)
                        .foregroundStyle(.white)
                default:
                    Text(readLeft > 0 ? "Warte \(readLeft)s …" : "Bereit zur Bestätigung")
                        .foregroundStyle(TimepayTheme.accentCyan)
                }
            }
            .font(.system(size: 14, weight: .medium, design: .rounded))

            if !error.isEmpty {
                Text(error).foregroundStyle(TimepayTheme.danger)
            }

            Spacer()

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
                .foregroundStyle(TimepayTheme.textSecondary)
                .frame(maxWidth: .infinity)
        }
        .padding(22)
        .background(TimepayTheme.backgroundTop.ignoresSafeArea())
        .preferredColorScheme(.dark)
        .onChange(of: step) { _, new in
            if new == 3 {
                readLeft = 10
                tick()
            }
        }
    }

    private var stepTitle: String {
        switch step {
        case 0: return "Schutzdauer"
        case 1: return "Was wird geschützt?"
        case 2: return "Warnhinweis"
        default: return "Bestätigen"
        }
    }

    private var buttonTitle: String {
        switch step {
        case 0, 1: return "Weiter"
        case 2: return "Weiter"
        default: return readLeft > 0 ? "Bitte warten…" : "Mit \(BiometricAuth.biometryLabel) aktivieren"
        }
    }

    private var canAdvance: Bool {
        if busy { return false }
        if step == 2 { return confirmed }
        if step == 3 { return readLeft == 0 }
        return true
    }

    private func bullet(_ text: String) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: "checkmark.shield.fill").foregroundStyle(TimepayTheme.accentCyan)
            Text(text).foregroundStyle(.white)
        }
    }

    private func tick() {
        guard step == 3, readLeft > 0 else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1) {
            guard step == 3 else { return }
            readLeft = max(0, readLeft - 1)
            tick()
        }
    }

    private func advance() {
        if step < 3 {
            PaymentHaptics.medium()
            step += 1
            return
        }
        busy = true
        Task {
            let ok = await BiometricAuth.authorizeSensitive(reason: "Globalen Änderungsschutz aktivieren")
            await MainActor.run {
                guard ok else {
                    busy = false
                    error = "Abgebrochen"
                    PaymentHaptics.error()
                    return
                }
                let s = PaymentService.shared.settings(in: modelContext)
                let now = Date().timeIntervalSince1970
                s.globalGuardActive = true
                s.globalGuardStartedAt = now
                s.globalGuardDurationSeconds = durationSeconds
                s.globalGuardUntil = now + Double(durationSeconds)
                modelContext.insert(LimitChangeLog(summary: "Globaler Änderungsschutz \(PaymentService.lockLabel(durationSeconds))"))
                try? modelContext.save()
                TimepayNotifier.scheduleGlobalGuardEnd(at: Date(timeIntervalSince1970: s.globalGuardUntil))
                busy = false
                PaymentHaptics.success()
                onDone()
                dismiss()
            }
        }
    }
}

struct GlobalGuardDeactivateSheet: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    var onDone: () -> Void

    @State private var step = 0
    @State private var readLeft = 10
    @State private var confirmed = false
    @State private var busy = false
    @State private var error = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Änderungsschutz aufheben")
                .font(.system(size: 22, weight: .bold, design: .rounded))
                .foregroundStyle(.white)
            Text("Dieselbe Sorgfalt wie beim Aktivieren — kein schneller Notausgang.")
                .font(.system(size: 13, weight: .medium, design: .rounded))
                .foregroundStyle(TimepayTheme.textSecondary)

            if step == 0 {
                Toggle("Ich will den Schutz bewusst beenden", isOn: $confirmed)
                    .tint(TimepayTheme.accentCyan)
                    .foregroundStyle(.white)
            } else {
                Text(readLeft > 0 ? "Warte \(readLeft)s …" : "Bereit")
                    .foregroundStyle(TimepayTheme.accentCyan)
            }

            if !error.isEmpty { Text(error).foregroundStyle(TimepayTheme.danger) }

            Spacer()

            Button {
                if step == 0 {
                    guard confirmed else { return }
                    step = 1
                    readLeft = 10
                    tick()
                    return
                }
                guard readLeft == 0 else { return }
                busy = true
                Task {
                    let ok = await BiometricAuth.authorizeSensitive(reason: "Änderungsschutz aufheben")
                    await MainActor.run {
                        busy = false
                        guard ok else { error = "Abgebrochen"; PaymentHaptics.error(); return }
                        let s = PaymentService.shared.settings(in: modelContext)
                        s.globalGuardActive = false
                        s.globalGuardUntil = 0
                        s.globalGuardStartedAt = 0
                        s.globalGuardDurationSeconds = 0
                        modelContext.insert(LimitChangeLog(summary: "Globaler Änderungsschutz aufgehoben"))
                        try? modelContext.save()
                        PaymentHaptics.success()
                        onDone()
                        dismiss()
                    }
                }
            } label: {
                Text(step == 0 ? "Weiter" : (readLeft > 0 ? "Warten…" : "Mit \(BiometricAuth.biometryLabel) aufheben"))
                    .font(.system(size: 16, weight: .bold, design: .rounded))
                    .foregroundStyle(.black)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .background(TimepayTheme.accentCyan, in: Capsule())
            }
            .buttonStyle(GlassPrimaryButtonStyle())
            .disabled(busy || (step == 0 && !confirmed) || (step == 1 && readLeft > 0))

            Button("Abbrechen") { dismiss() }
                .foregroundStyle(TimepayTheme.textSecondary)
                .frame(maxWidth: .infinity)
        }
        .padding(22)
        .background(TimepayTheme.backgroundTop.ignoresSafeArea())
        .preferredColorScheme(.dark)
    }

    private func tick() {
        guard step == 1, readLeft > 0 else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1) {
            readLeft = max(0, readLeft - 1)
            tick()
        }
    }
}

private enum GuardUnit: String, CaseIterable, Identifiable {
    case seconds, minutes, hours, days, weeks
    var id: String { rawValue }
    var title: String {
        switch self {
        case .seconds: return "Sek."
        case .minutes: return "Min."
        case .hours: return "Std."
        case .days: return "Tage"
        case .weeks: return "Wochen"
        }
    }
    var seconds: Int {
        switch self {
        case .seconds: return 1
        case .minutes: return 60
        case .hours: return 3600
        case .days: return 86400
        case .weeks: return 7 * 86400
        }
    }
    var max: Int {
        switch self {
        case .seconds: return 600
        case .minutes: return 180
        case .hours: return 168
        case .days: return 30
        case .weeks: return 8
        }
    }
}
