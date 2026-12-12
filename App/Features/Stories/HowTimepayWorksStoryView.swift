import SwiftUI

/// „Wie funktioniert TIMEPAY?“ — NFC → Pay → Unlock in 5 3D-Screens.
struct HowTimepayWorksStoryView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var page = 0
    @State private var volumePulse = false
    @State private var faceOK = false
    @State private var balance: Int = 60
    @State private var burst = false
    @State private var countdown = 10
    @State private var refundFlash = false
    @State private var timerTask: Task<Void, Never>?

    var body: some View {
        StoryChrome(pageCount: 5, page: $page, onClose: { dismiss() }) { index in
            VStack(spacing: 22) {
                Spacer(minLength: 4)
                Group {
                    switch index {
                    case 0: nfcPage
                    case 1: volumeFacePage
                    case 2: debitPage
                    case 3: unlockPage
                    default: stornoPage
                    }
                }
                Spacer(minLength: 4)
            }
        }
        .onChange(of: page) { _, new in
            timerTask?.cancel()
            switch new {
            case 1:
                volumePulse = false
                faceOK = false
                withAnimation(.easeInOut(duration: 0.9).repeatForever(autoreverses: true)) {
                    volumePulse = true
                }
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.1) {
                    withAnimation(.spring(response: 0.45, dampingFraction: 0.75)) { faceOK = true }
                    PaymentHaptics.success()
                }
            case 2:
                balance = 60
                burst = false
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
                    withAnimation(.spring(response: 0.5, dampingFraction: 0.78)) {
                        balance = 55
                        burst = true
                    }
                    PaymentHaptics.medium()
                }
            case 3:
                countdown = 10
                startCountdown()
            case 4:
                refundFlash = false
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                    withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) { refundFlash = true }
                    PaymentHaptics.success()
                }
            default:
                break
            }
        }
        .onDisappear { timerTask?.cancel() }
    }

    // MARK: - Pages

    private var nfcPage: some View {
        VStack(spacing: 20) {
            StoryStage {
                StoryCardReader3D()
            }
            StoryHeadline(
                title: "Ans Lesegerät halten",
                subtitle: "Wie kontaktlos bezahlen: Handy an den NFC-Reader — TIMEPAY startet den Flow."
            )
        }
    }

    private var volumeFacePage: some View {
        VStack(spacing: 20) {
            StoryStage {
                HStack(spacing: 28) {
                    VStack(spacing: 10) {
                        ZStack {
                            Circle()
                                .fill(.ultraThinMaterial)
                                .frame(width: 88, height: 88)
                                .overlay(Circle().strokeBorder(TimepayTheme.glassStrokeGradient, lineWidth: 1.2))
                                .scaleEffect(volumePulse ? 1.08 : 0.94)
                            Image(systemName: "speaker.plus.fill")
                                .font(.system(size: 32, weight: .semibold))
                                .foregroundStyle(TimepayTheme.accentCyan)
                                .symbolEffect(.bounce, value: volumePulse)
                        }
                        Text("2× Lauter")
                            .font(.system(size: 13, weight: .semibold, design: .rounded))
                            .foregroundStyle(.white.opacity(0.8))
                    }
                    .rotation3DEffect(.degrees(volumePulse ? 8 : -8), axis: (x: 0, y: 1, z: 0), perspective: 0.7)

                    Image(systemName: "arrow.right")
                        .foregroundStyle(.white.opacity(0.35))

                    VStack(spacing: 10) {
                        ZStack {
                            Circle()
                                .fill(.ultraThinMaterial)
                                .frame(width: 88, height: 88)
                                .overlay {
                                    if faceOK {
                                        Circle().strokeBorder(TimepayTheme.success.opacity(0.85), lineWidth: 1.4)
                                    } else {
                                        Circle().strokeBorder(TimepayTheme.glassStrokeGradient, lineWidth: 1.4)
                                    }
                                }
                                .shadow(color: faceOK ? TimepayTheme.success.opacity(0.4) : .clear, radius: 14)
                            Image(systemName: faceOK ? "checkmark" : "faceid")
                                .font(.system(size: 32, weight: .bold))
                                .foregroundStyle(faceOK ? TimepayTheme.success : .white)
                                .contentTransition(.symbolEffect(.replace))
                        }
                        Text("Face ID")
                            .font(.system(size: 13, weight: .semibold, design: .rounded))
                            .foregroundStyle(.white.opacity(0.8))
                    }
                    .rotation3DEffect(.degrees(faceOK ? 0 : -12), axis: (x: 0.2, y: 1, z: 0), perspective: 0.65)
                }
            }
            StoryHeadline(
                title: "Bestätigen wie Apple Pay",
                subtitle: "Zweimal Lauter, dann Face ID. Zweimal Leiser bricht ab."
            )
        }
    }

    private var debitPage: some View {
        VStack(spacing: 20) {
            StoryStage {
                ZStack {
                    if burst {
                        ForEach(0..<8, id: \.self) { i in
                            Circle()
                                .fill(TimepayTheme.success.opacity(0.7))
                                .frame(width: 6, height: 6)
                                .offset(y: -70)
                                .rotationEffect(.degrees(Double(i) * 45))
                        }
                    }

                    VStack(spacing: 12) {
                        Text("Guthaben")
                            .font(.system(size: 13, weight: .semibold, design: .rounded))
                            .foregroundStyle(TimepayTheme.textSecondary)
                        Text("\(balance)")
                            .font(.system(size: 56, weight: .bold, design: .rounded).monospacedDigit())
                            .foregroundStyle(.white)
                            .contentTransition(.numericText())
                        Text(burst ? "−5 Min gebucht" : "…")
                            .font(.system(size: 15, weight: .bold, design: .rounded))
                            .foregroundStyle(burst ? TimepayTheme.success : TimepayTheme.textSecondary)
                    }
                    .padding(24)
                    .background {
                        RoundedRectangle(cornerRadius: 24, style: .continuous)
                            .fill(.ultraThinMaterial)
                            .overlay {
                                RoundedRectangle(cornerRadius: 24, style: .continuous)
                                    .strokeBorder(TimepayTheme.glassStrokeGradient, lineWidth: 1.1)
                            }
                    }
                    .rotation3DEffect(.degrees(burst ? 0 : 18), axis: (x: 0.3, y: 1, z: 0), perspective: 0.65)
                    .scaleEffect(burst ? 1 : 0.92)
                }
            }
            StoryHeadline(
                title: "Minuten werden abgebucht",
                subtitle: "1, 5 oder 10 Minuten vom Zeitkonto — klar im Kontoauszug."
            )
        }
    }

    private var unlockPage: some View {
        VStack(spacing: 20) {
            StoryStage {
                VStack(spacing: 16) {
                    HStack(spacing: 12) {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundStyle(TimepayTheme.success)
                            .font(.system(size: 28))
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Freigeschaltet")
                                .font(.system(size: 16, weight: .bold, design: .rounded))
                                .foregroundStyle(.white)
                            Text("Kurzbefehl / Jomo")
                                .font(.system(size: 12, weight: .medium, design: .rounded))
                                .foregroundStyle(TimepayTheme.textSecondary)
                        }
                        Spacer()
                        Text("0:\(String(format: "%02d", countdown))")
                            .font(.system(size: 22, weight: .bold, design: .rounded).monospacedDigit())
                            .foregroundStyle(.white)
                            .contentTransition(.numericText())
                    }
                    .padding(16)
                    .background {
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .fill(Color.black.opacity(0.45))
                            .overlay {
                                RoundedRectangle(cornerRadius: 18, style: .continuous)
                                    .strokeBorder(Color.white.opacity(0.15), lineWidth: 1)
                            }
                    }
                    .rotation3DEffect(.degrees(8), axis: (x: 1, y: 0, z: 0), perspective: 0.7)

                    Text("Live Activity zählt die Restzeit")
                        .font(.system(size: 13, weight: .medium, design: .rounded))
                        .foregroundStyle(TimepayTheme.textSecondary)
                }
                .padding(.horizontal, 20)
            }
            StoryHeadline(
                title: "Unlock + Countdown",
                subtitle: "Nach der Zahlung startet dein Unlock-Kurzbefehl. Die Live Activity läuft mit."
            )
        }
    }

    private var stornoPage: some View {
        VStack(spacing: 20) {
            StoryStage {
                VStack(spacing: 14) {
                    Image(systemName: "arrow.uturn.backward.circle.fill")
                        .font(.system(size: 44, weight: .semibold))
                        .foregroundStyle(TimepayTheme.accentCyan)
                        .symbolEffect(.pulse, isActive: refundFlash)
                        .rotation3DEffect(.degrees(refundFlash ? 0 : -25), axis: (x: 0, y: 1, z: 0), perspective: 0.6)

                    Text(refundFlash ? "+4 Min gutgeschrieben" : "Storno…")
                        .font(.system(size: 20, weight: .bold, design: .rounded))
                        .foregroundStyle(refundFlash ? TimepayTheme.success : .white)
                        .contentTransition(.numericText())

                    Text("Nur volle Minuten · Rest < 1 Min = 0")
                        .font(.system(size: 12, weight: .medium, design: .rounded))
                        .foregroundStyle(TimepayTheme.textSecondary)
                }
            }
            StoryHeadline(
                title: "Volle Kontrolle",
                subtitle: "Session stornieren in der App. Restzeit abrunden und zurück aufs Konto. Setup unter Konto."
            )
        }
    }

    private func startCountdown() {
        timerTask?.cancel()
        timerTask = Task { @MainActor in
            while countdown > 0 {
                try? await Task.sleep(nanoseconds: 700_000_000)
                guard !Task.isCancelled else { return }
                withAnimation(.easeOut(duration: 0.15)) { countdown -= 1 }
            }
        }
    }
}
