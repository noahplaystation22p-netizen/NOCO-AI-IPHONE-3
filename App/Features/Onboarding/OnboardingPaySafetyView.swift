import SwiftUI

/// Kurz: Doppel-Scan, Cooling Period, Payment Cooldown.
struct OnboardingPaySafetyView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var page = 0

    var body: some View {
        OnboardingChrome(
            pageCount: 3,
            page: $page,
            finishTitle: "Verstanden",
            onClose: { dismiss() },
            onFinished: { OnboardingProgress.paySafetyDone = true }
        ) { index in
            VStack(spacing: 16) {
                Spacer(minLength: 4)
                Group {
                    switch index {
                    case 0: sceneDebounce
                    case 1: sceneCooling
                    default: sceneCooldown
                    }
                }
                Spacer(minLength: 4)
            }
        }
    }

    private var sceneDebounce: some View {
        VStack(spacing: 14) {
            StoryStage(height: 160) {
                Image(systemName: "wave.3.right.circle.fill")
                    .font(.system(size: 56, weight: .medium))
                    .foregroundStyle(TimepayTheme.accentCyan)
                    .symbolEffect(.pulse)
            }
            StoryHeadline(
                title: "Doppel-Scan-Schutz",
                subtitle: "Verhindert doppelte NFC- oder URL-Zahlungen: dieselbe Zahlung wird nur einmal gebucht — das ist kein Face-ID-Schutz."
            )
        }
    }

    private var sceneCooling: some View {
        VStack(spacing: 14) {
            StoryStage(height: 180) {
                ZStack {
                    Circle()
                        .stroke(Color.white.opacity(0.12), lineWidth: 8)
                        .frame(width: 110, height: 110)
                    Circle()
                        .trim(from: 0, to: 0.72)
                        .stroke(TimepayTheme.accentCyan, style: StrokeStyle(lineWidth: 8, lineCap: .round))
                        .frame(width: 110, height: 110)
                        .rotationEffect(.degrees(-90))
                    Text("0:42")
                        .font(.system(size: 28, weight: .bold, design: .rounded).monospacedDigit())
                        .foregroundStyle(.white)
                }
            }
            StoryHeadline(
                title: "Cooling Period",
                subtitle: "Vor der Auszahlung warten: Minuten sind reserviert, du bleibst in der App und tippst danach bewusst auf „Jetzt bezahlen“."
            )
        }
    }

    private var sceneCooldown: some View {
        VStack(spacing: 14) {
            StoryStage(height: 160) {
                Image(systemName: "pause.circle.fill")
                    .font(.system(size: 56, weight: .medium))
                    .foregroundStyle(TimepayTheme.accentCyan)
            }
            StoryHeadline(
                title: "Payment Cooldown",
                subtitle: "Nach einer erfolgreichen Zahlung kurz keine neue: verhindert Ketten-Auszahlungen. Abbrüche starten keinen Cooldown."
            )
        }
    }
}
