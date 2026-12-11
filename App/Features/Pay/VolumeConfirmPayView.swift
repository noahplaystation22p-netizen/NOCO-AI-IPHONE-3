import SwiftUI

/// NFC/Shortcuts open this sheet: cool idle animation → Volume↑↑ → Face ID → debit → success + unlock.
struct VolumeConfirmPayView: View {
    let minutes: Int
    var onFinished: () -> Void

    @Environment(\.modelContext) private var modelContext
    @StateObject private var volume = VolumeButtonMonitor()
    @State private var phase: Phase = .awaitVolume
    @State private var pulse = false
    @State private var ring = false
    @State private var errorText: String?

    enum Phase: Equatable {
        case awaitVolume
        case authenticating
        case processing
        case success
        case cancelled
        case failed(String)
    }

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            // Soft ambient glow only — no busy backgrounds
            Circle()
                .fill(TimepayTheme.accentBlue.opacity(0.2))
                .frame(width: 280, height: 280)
                .blur(radius: 60)
                .scaleEffect(pulse ? 1.15 : 0.9)
                .offset(y: -40)

            VStack(spacing: 28) {
                Spacer()

                ZStack {
                    Circle()
                        .strokeBorder(Color.white.opacity(0.12), lineWidth: 1)
                        .frame(width: 160, height: 160)
                        .scaleEffect(ring ? 1.08 : 0.94)
                        .opacity(ring ? 0.35 : 0.8)

                    Circle()
                        .fill(.ultraThinMaterial)
                        .frame(width: 132, height: 132)
                        .overlay {
                            Circle().strokeBorder(TimepayTheme.glassStrokeGradient, lineWidth: 1.2)
                        }

                    Image(systemName: phaseIcon)
                        .font(.system(size: 44, weight: .medium))
                        .foregroundStyle(.white)
                        .symbolEffect(.pulse, isActive: phase == .awaitVolume)
                }

                Text(titleText)
                    .font(.system(size: 28, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                    .multilineTextAlignment(.center)

                if phase == .awaitVolume {
                    VStack(spacing: 10) {
                        Text("\(minutes) Minute\(minutes == 1 ? "" : "n") bezahlen")
                            .font(.system(size: 18, weight: .semibold, design: .rounded))
                            .foregroundStyle(TimepayTheme.accentCyan)

                        instructionPill(icon: "speaker.plus.fill", text: "Zweimal Lauter → bezahlen")
                        instructionPill(icon: "speaker.minus.fill", text: "Zweimal Leiser → abbrechen")
                    }
                }

                if case .failed(let msg) = phase {
                    Text(msg)
                        .font(.system(size: 15, weight: .medium, design: .rounded))
                        .foregroundStyle(TimepayTheme.danger)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 24)
                }

                if let errorText {
                    Text(errorText)
                        .font(.caption)
                        .foregroundStyle(TimepayTheme.danger)
                }

                Spacer()

                if phase == .success || phase == .cancelled || isFailed {
                    Button(phase == .success ? "Fertig" : "Schließen") {
                        onFinished()
                    }
                    .font(.system(size: 17, weight: .semibold, design: .rounded))
                    .foregroundStyle(.black)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 16)
                    .background(Color.white, in: Capsule())
                    .padding(.horizontal, 28)
                    .padding(.bottom, 36)
                } else {
                    Color.clear.frame(height: 36)
                }
            }
            .padding(.horizontal, 20)
        }
        .onAppear {
            withAnimation(.easeInOut(duration: 1.4).repeatForever(autoreverses: true)) {
                pulse = true
                ring = true
            }
            volume.onEvent = { event in
                guard phase == .awaitVolume else { return }
                switch event {
                case .doubleVolumeUp:
                    Task { await confirmPay() }
                case .doubleVolumeDown:
                    cancelPay()
                }
            }
            volume.start()
        }
        .onDisappear {
            volume.stop()
        }
    }

    private var isFailed: Bool {
        if case .failed = phase { return true }
        return false
    }

    private var titleText: String {
        switch phase {
        case .awaitVolume: return "Bereit"
        case .authenticating: return "Face ID"
        case .processing: return "Zahlung…"
        case .success: return "Bezahlt"
        case .cancelled: return "Abgebrochen"
        case .failed: return "Fehlgeschlagen"
        }
    }

    private var phaseIcon: String {
        switch phase {
        case .awaitVolume: return "wave.3.right"
        case .authenticating: return "faceid"
        case .processing: return "hourglass"
        case .success: return "checkmark"
        case .cancelled: return "xmark"
        case .failed: return "exclamationmark.triangle"
        }
    }

    private func instructionPill(icon: String, text: String) -> some View {
        HStack(spacing: 10) {
            Image(systemName: icon)
            Text(text)
                .font(.system(size: 14, weight: .semibold, design: .rounded))
        }
        .foregroundStyle(.white.opacity(0.9))
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(.ultraThinMaterial, in: Capsule())
        .overlay(Capsule().strokeBorder(Color.white.opacity(0.15), lineWidth: 1))
    }

    @MainActor
    private func confirmPay() async {
        phase = .authenticating
        volume.stop()
        let ok = await BiometricAuth.authorizePayment()
        guard ok else {
            phase = .failed("Face ID abgebrochen")
            return
        }
        phase = .processing
        let request = PaymentRequest(
            amountMinutes: minutes,
            requestId: UUID().uuidString,
            source: .appIntent
        )
        let result = PaymentService.shared.attemptPayment(request, in: modelContext)
        if result.success {
            phase = .success
            if PaymentService.shared.settings(in: modelContext).soundEnabled {
                PaymentSoundPlayer.shared.playSuccess()
            }
            let name = PaymentService.shared.settings(in: modelContext).unlockShortcutName
            try? await Task.sleep(nanoseconds: 450_000_000)
            PaymentService.shared.openUnlockShortcut(named: name)
        } else {
            phase = .failed(result.message)
        }
    }

    private func cancelPay() {
        volume.stop()
        phase = .cancelled
    }
}
