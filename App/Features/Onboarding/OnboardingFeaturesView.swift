import SwiftUI

/// „Was kann TIMEPAY alles?“ — Feature-Tour mit kurzen Demo-Szenen.
struct OnboardingFeaturesView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var page = 0

    private let scenes: [FeatureScene] = FeatureScene.all

    var body: some View {
        OnboardingChrome(
            pageCount: scenes.count,
            page: $page,
            finishTitle: "TIMEPAY verwenden",
            onClose: { dismiss() },
            onFinished: { OnboardingProgress.featuresDone = true }
        ) { index in
            FeatureScenePage(scene: scenes[index], page: page)
        }
    }
}

private struct FeatureScene: Identifiable {
    let id: String
    let title: String
    let subtitle: String
    let kind: Kind

    enum Kind {
        case wallet, pay, quest, salary, savings, donate
        case freeze, schedule, cooling, cooldown, guardLock
        case dailyLimit, prebook, nfc, winter, settings, finale
    }

    static let all: [FeatureScene] = [
        .init(id: "wallet", title: "TIMEPAY Wallet", subtitle: "Kontostand, verfügbare Minuten und letzte Buchungen auf deiner Karte.", kind: .wallet),
        .init(id: "pay", title: "Bezahlen", subtitle: "1, 5 oder 10 Minuten wählen, bestätigen, Face ID — dann Freischaltung über Kurzbefehl.", kind: .pay),
        .init(id: "quest", title: "Quests", subtitle: "Eigene Aufgaben mit Belohnung. Nach Abschluss werden Minuten gutgeschrieben.", kind: .quest),
        .init(id: "salary", title: "Monatsgehalt", subtitle: "Regelmäßiges Zeitbudget — mit Benachrichtigung, wenn es ankommt.", kind: .salary),
        .init(id: "savings", title: "Sparkonto", subtitle: "Minuten sicher zur Seite legen. Rückübertragung ist geschützt.", kind: .savings),
        .init(id: "donate", title: "Spenden", subtitle: "Minuten verlassen dein Wallet endgültig — symbolisch für bewusst eingesetzte Zeit. Keine Geldspende.", kind: .donate),
        .init(id: "freeze", title: "Wallet einfrieren", subtitle: "Während der Freeze-Zeit sind normale Auszahlungen gesperrt.", kind: .freeze),
        .init(id: "schedule", title: "Automatische Sperrzeiten", subtitle: "Wochenblöcke für Arbeit, Lernen oder Freizeit — automatisch aktiv.", kind: .schedule),
        .init(id: "cooling", title: "Cooling Period", subtitle: "Nach der Reservierung Countdown, dann ausdrückliche Bestätigung mit Face ID.", kind: .cooling),
        .init(id: "cooldown", title: "Payment Cooldown", subtitle: "Nach einer Zahlung kurz warten, bevor die nächste möglich ist.", kind: .cooldown),
        .init(id: "guard", title: "Globaler Änderungsschutz", subtitle: "Sicherheitsrelevante Einstellungen lassen sich für eine Dauer sperren.", kind: .guardLock),
        .init(id: "limit", title: "Tageslimit", subtitle: "Dein Tagesbudget bleibt im Blick — Limit und Verbrauch sichtbar.", kind: .dailyLimit),
        .init(id: "prebook", title: "PRE-BOOKING", subtitle: "Nutzung vorausplanen, Rabatt nutzen, später bewusst einlösen.", kind: .prebook),
        .init(id: "nfc", title: "NFC & Kurzbefehle", subtitle: "Handy an den Tag — TIMEPAY öffnet die Zahlung und steuert Freischaltung.", kind: .nfc),
        .init(id: "winter", title: "Winter Edition", subtitle: "Im Kartenshop freischalten: deine gewählte Karte wirkt eingefroren, Schnee fällt im Hintergrund.", kind: .winter),
        .init(id: "settings", title: "Sicherheit & Einstellungen", subtitle: "Regeln individuell konfigurieren und schützen — unter Konto.", kind: .settings),
        .init(id: "finale", title: "Das ist TIMEPAY.", subtitle: "Deine Zeit. Deine Regeln. Deine Entscheidung.", kind: .finale)
    ]
}

private struct FeatureScenePage: View {
    let scene: FeatureScene
    let page: Int
    @State private var salaryFlash = false
    @State private var donateGone = false
    @State private var cooldownLeft = 3
    @State private var limitUsed = 40

    var body: some View {
        VStack(spacing: 16) {
            Spacer(minLength: 2)
            StoryStage(height: scene.kind == .finale ? 160 : 170) {
                demo
                    .id("\(scene.id)-\(page)")
            }
            StoryHeadline(title: scene.title, subtitle: scene.subtitle)
            Spacer(minLength: 2)
        }
        .onAppear { boot() }
    }

    @ViewBuilder
    private var demo: some View {
        switch scene.kind {
        case .wallet:
            VStack(spacing: 8) {
                OnboardingDemo.CardBalance(balance: 120, maxHeight: 72)
                    .padding(.horizontal, 24)
                HStack {
                    Text("−5 Min TikTok").foregroundStyle(TimepayTheme.textSecondary)
                    Spacer()
                    Text("heute").foregroundStyle(TimepayTheme.textSecondary)
                }
                .font(.system(size: 12, weight: .medium, design: .rounded))
                .padding(.horizontal, 18)
            }
        case .pay:
            OnboardingDemo.PayFlow(compact: true).padding(.horizontal, 12)
        case .quest:
            OnboardingDemo.QuestDemo().padding(.horizontal, 16)
        case .salary:
            VStack(spacing: 8) {
                Text(salaryFlash ? "+180 Min" : "Gehalt…")
                    .font(.system(size: 36, weight: .bold, design: .rounded))
                    .foregroundStyle(salaryFlash ? TimepayTheme.success : .white)
                Text("Wöchentlich oder monatlich")
                    .font(.system(size: 13, weight: .medium, design: .rounded))
                    .foregroundStyle(TimepayTheme.textSecondary)
            }
        case .savings:
            OnboardingDemo.SavingsDemo().padding(.horizontal, 12)
        case .donate:
            VStack(spacing: 10) {
                Text(donateGone ? "0 Min gespendet" : "15 Min → Spende")
                    .font(.system(size: 20, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                Image(systemName: donateGone ? "heart.fill" : "heart")
                    .font(.system(size: 40, weight: .medium))
                    .foregroundStyle(TimepayTheme.accentCyan)
            }
        case .freeze:
            OnboardingDemo.FreezeCard().padding(.horizontal, 8)
        case .schedule:
            OnboardingDemo.ScheduleDemo()
        case .cooling:
            OnboardingDemo.CoolingDemo()
        case .cooldown:
            VStack(spacing: 8) {
                Text("Nächste Zahlung in")
                    .font(.system(size: 13, weight: .medium, design: .rounded))
                    .foregroundStyle(TimepayTheme.textSecondary)
                Text("0:0\(max(0, cooldownLeft))")
                    .font(.system(size: 40, weight: .bold, design: .rounded).monospacedDigit())
                    .foregroundStyle(TimepayTheme.accentCyan)
            }
        case .guardLock:
            OnboardingDemo.ShieldDemo()
        case .dailyLimit:
            VStack(spacing: 10) {
                ProgressView(value: Double(limitUsed), total: 120)
                    .tint(TimepayTheme.accentCyan)
                    .padding(.horizontal, 28)
                Text("\(limitUsed) / 120 Min heute")
                    .font(.system(size: 16, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
            }
        case .prebook:
            OnboardingDemo.PreBookDemo()
        case .nfc:
            StoryCardReader3D().scaleEffect(0.85)
        case .winter:
            OnboardingDemo.WinterDemo().padding(.horizontal, 10)
        case .settings:
            VStack(alignment: .leading, spacing: 8) {
                settingsRow("Tageslimit", "180 Min")
                settingsRow("Cooldown", "30 Sek")
                settingsRow("Änderungsschutz", "24 Std")
            }
            .padding(.horizontal, 20)
        case .finale:
            VStack(spacing: 12) {
                OnboardingDemo.CardBalance(balance: 120, maxHeight: 72)
                    .padding(.horizontal, 28)
                Text("TIMEPAY")
                    .font(.system(size: 22, weight: .heavy, design: .rounded))
                    .foregroundStyle(TimepayTheme.accentCyan)
            }
        }
    }

    private func settingsRow(_ title: String, _ value: String) -> some View {
        HStack {
            Text(title).foregroundStyle(.white)
            Spacer()
            Text(value).foregroundStyle(TimepayTheme.textSecondary)
        }
        .font(.system(size: 14, weight: .semibold, design: .rounded))
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(Color.white.opacity(0.08), in: Capsule())
    }

    private func boot() {
        salaryFlash = false
        donateGone = false
        cooldownLeft = 3
        limitUsed = 40
        switch scene.kind {
        case .salary:
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.7) {
                withAnimation(.spring(response: 0.45, dampingFraction: 0.8)) { salaryFlash = true }
                PaymentHaptics.success()
            }
        case .donate:
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.9) {
                withAnimation { donateGone = true }
                PaymentHaptics.soft()
            }
        case .cooldown:
            tickCooldown()
        case .dailyLimit:
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                withAnimation(.easeOut(duration: 0.8)) { limitUsed = 95 }
            }
        default:
            break
        }
    }

    private func tickCooldown() {
        guard cooldownLeft > 0 else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
            cooldownLeft -= 1
            tickCooldown()
        }
    }
}
