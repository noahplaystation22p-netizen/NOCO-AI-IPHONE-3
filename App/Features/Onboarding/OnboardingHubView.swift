import SwiftUI

/// Einstellungen → TIMEPAY kennenlernen: alle Präsentationen erneut starten.
struct OnboardingHubView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var showWhat = false
    @State private var showWhy = false
    @State private var showFeatures = false
    @State private var showHow = false
    @State private var showFreeze = false
    @State private var showEarn = false
    @State private var showPaySafety = false
    @State private var showLifetime = false

    var body: some View {
        NavigationStack {
            ZStack {
                LiquidGlassBackground()
                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Kurze Präsentationen. Jederzeit überspringbar — und jederzeit wieder öffnen.")
                            .font(.system(size: 14, weight: .medium, design: .rounded))
                            .foregroundStyle(TimepayTheme.textSecondary)
                            .padding(.bottom, 4)

                        hubRow(
                            icon: "plus.circle.fill",
                            title: "Wie kann ich Minuten verdienen?",
                            subtitle: "Quests · Gehalt · Freeze · Streak",
                            done: OnboardingProgress.earnDone
                        ) { showEarn = true }

                        hubRow(
                            icon: "shield.lefthalf.filled",
                            title: "Doppel-Scan, Cooling & Cooldown",
                            subtitle: "Drei Schutzregeln kurz erklärt",
                            done: OnboardingProgress.paySafetyDone
                        ) { showPaySafety = true }

                        hubRow(
                            icon: "sparkles",
                            title: "Was ist TIMEPAY?",
                            subtitle: "Grundidee in wenigen Sekunden",
                            done: OnboardingProgress.whatDone
                        ) { showWhat = true }

                        hubRow(
                            icon: "heart.text.square",
                            title: "Wozu ist TIMEPAY?",
                            subtitle: "Der Sinn hinter der App",
                            done: OnboardingProgress.whyDone
                        ) { showWhy = true }

                        hubRow(
                            icon: "square.grid.2x2.fill",
                            title: "Was kann TIMEPAY alles?",
                            subtitle: "Alle Funktionen animiert",
                            done: OnboardingProgress.featuresDone
                        ) { showFeatures = true }

                        Text("Zusätzlich")
                            .font(.system(size: 13, weight: .bold, design: .rounded))
                            .foregroundStyle(TimepayTheme.textSecondary)
                            .padding(.top, 10)

                        hubRow(
                            icon: "wave.3.right",
                            title: "NFC & Zahlung im Detail",
                            subtitle: "Lesegerät → Volume → Unlock",
                            done: false
                        ) { showHow = true }

                        hubRow(
                            icon: "snowflake",
                            title: "Warum Konto einfrieren?",
                            subtitle: "Fokus, Lernen, Gespräche",
                            done: false
                        ) { showFreeze = true }

                        hubRow(
                            icon: "hourglass",
                            title: "Lebenszeit-Rechner",
                            subtitle: "Stunden/Tag → Jahre deines Lebens",
                            done: false
                        ) { showLifetime = true }
                    }
                    .padding(.horizontal, 20)
                    .padding(.bottom, 40)
                }
            }
            .navigationTitle("TIMEPAY kennenlernen")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Fertig") { dismiss() }
                        .foregroundStyle(TimepayTheme.accentCyan)
                }
            }
            .preferredColorScheme(.dark)
        }
        .fullScreenCover(isPresented: $showEarn) { OnboardingEarnMinutesView() }
        .fullScreenCover(isPresented: $showPaySafety) { OnboardingPaySafetyView() }
        .fullScreenCover(isPresented: $showWhat) { OnboardingWhatIsView() }
        .fullScreenCover(isPresented: $showWhy) { OnboardingWhyView() }
        .fullScreenCover(isPresented: $showFeatures) { OnboardingFeaturesView() }
        .fullScreenCover(isPresented: $showHow) { HowTimepayWorksStoryView() }
        .fullScreenCover(isPresented: $showFreeze) { AccountFreezeStoryView() }
        .fullScreenCover(isPresented: $showLifetime) { WhyTimepayStoryView() }
    }

    private func hubRow(
        icon: String,
        title: String,
        subtitle: String,
        done: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button {
            PaymentHaptics.soft()
            action()
        } label: {
            HStack(spacing: 14) {
                Image(systemName: icon)
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(TimepayTheme.accentCyan)
                    .frame(width: 40, height: 40)
                    .background(Color.white.opacity(0.08), in: Circle())
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.system(size: 16, weight: .semibold, design: .rounded))
                        .foregroundStyle(.white)
                    Text(subtitle)
                        .font(.system(size: 12, weight: .medium, design: .rounded))
                        .foregroundStyle(TimepayTheme.textSecondary)
                }
                Spacer()
                if done {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(TimepayTheme.success)
                }
                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(.white.opacity(0.35))
            }
            .padding(14)
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .strokeBorder(Color.white.opacity(0.12), lineWidth: 1)
            }
        }
        .buttonStyle(.plain)
    }
}
