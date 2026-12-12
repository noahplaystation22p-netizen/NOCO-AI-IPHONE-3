import SwiftUI
import UIKit

/// NFC/Shortcuts → Volume↑↑ → Face ID → debit → success burst + unlock.
struct VolumeConfirmPayView: View {
    let initialMinutes: Int
    var onFinished: () -> Void

    @Environment(\.modelContext) private var modelContext
    @StateObject private var volume = VolumeButtonMonitor()
    @State private var minutes: Int
    @State private var phase: Phase = .awaitVolume
    @State private var pulse = false
    @State private var ring = false
    @State private var successBurst = false
    @State private var checkScale: CGFloat = 0.2
    @State private var checkOpacity: Double = 0
    @State private var ringExpand: CGFloat = 0.6
    @State private var ringOpacity: Double = 0
    @State private var sparkle = false
    @State private var cancelFlash = false
    @State private var dismissTask: Task<Void, Never>?
    @State private var dragOffset: CGFloat = 0

    init(minutes: Int, onFinished: @escaping () -> Void) {
        self.initialMinutes = minutes
        self.onFinished = onFinished
        let clamped: Int
        switch minutes {
        case 10: clamped = 10
        case 5: clamped = 5
        default: clamped = 1
        }
        _minutes = State(initialValue: clamped)
    }

    enum Phase: Equatable {
        case awaitVolume
        case authenticating
        case processing
        case success
        case cancelled
        case failed(String)
    }

    private var canInteractAmount: Bool { phase == .awaitVolume }

    var body: some View {
        ZStack {
            ZStack {
                (phase == .cancelled ? TimepayTheme.danger.opacity(0.55) : Color.black)
                    .ignoresSafeArea()
                    .animation(.easeOut(duration: 0.12), value: phase)
                Rectangle()
                    .fill(.ultraThinMaterial)
                    .ignoresSafeArea()
                    .opacity(phase == .cancelled ? 0.15 : 0.4)
            }

            ambientGlow

            VStack(spacing: 24) {
                Capsule()
                    .fill(Color.white.opacity(0.28))
                    .frame(width: 40, height: 5)
                    .padding(.top, 10)
                    .opacity(canInteractAmount ? 1 : 0)

                HStack {
                    Spacer()
                    Button {
                        forceClose()
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(.white.opacity(0.85))
                            .frame(width: 36, height: 36)
                            .background(.ultraThinMaterial, in: Circle())
                            .overlay(Circle().strokeBorder(Color.white.opacity(0.18), lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Schließen")
                }
                .padding(.horizontal, 20)

                Spacer()

                heroOrb

                Text(titleText)
                    .font(.system(size: 30, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                    .multilineTextAlignment(.center)
                    .animation(.easeOut(duration: 0.25), value: phase)

                if phase == .awaitVolume {
                    VStack(spacing: 12) {
                        Text("\(minutes) Minute\(minutes == 1 ? "" : "n") jetzt bezahlen")
                            .font(.system(size: 18, weight: .semibold, design: .rounded))
                            .foregroundStyle(TimepayTheme.accentCyan)
                            .contentTransition(.numericText())
                            .animation(.spring(response: 0.32, dampingFraction: 0.78), value: minutes)

                        instructionPill(icon: "speaker.plus.fill", text: "Zweimal Lauter → bezahlen")
                        instructionPill(icon: "speaker.minus.fill", text: "Zweimal Leiser → abbrechen")
                        Text("Nach unten wischen zum Schließen")
                            .font(.system(size: 12, weight: .medium, design: .rounded))
                            .foregroundStyle(.white.opacity(0.45))
                    }
                    .transition(.opacity.combined(with: .move(edge: .bottom)))
                }

                if phase == .success {
                    Text("Freigeschaltet")
                        .font(.system(size: 16, weight: .semibold, design: .rounded))
                        .foregroundStyle(TimepayTheme.success)
                        .transition(.opacity)
                }

                if phase == .cancelled {
                    Text("Abgebrochen")
                        .font(.system(size: 16, weight: .bold, design: .rounded))
                        .foregroundStyle(TimepayTheme.danger)
                        .scaleEffect(cancelFlash ? 1.08 : 0.92)
                }

                if case .failed(let msg) = phase {
                    Text(msg)
                        .font(.system(size: 15, weight: .medium, design: .rounded))
                        .foregroundStyle(TimepayTheme.danger)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 28)
                }

                Spacer()

                HStack(alignment: .bottom) {
                    if case .failed = phase {
                        Button("Nochmal") {
                            restartAwait()
                        }
                        .font(.system(size: 17, weight: .semibold, design: .rounded))
                        .foregroundStyle(.black)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .background(Color.white, in: Capsule())
                    } else {
                        Spacer()
                    }

                    AmountHoldSwitcher(minutes: $minutes, enabled: canInteractAmount)
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 36)
            }
            .offset(y: dragOffset)
        }
        .simultaneousGesture(dismissDrag)
        .onAppear {
            withAnimation(.easeInOut(duration: 1.8).repeatForever(autoreverses: true)) {
                pulse = true
                ring = true
            }
            bindVolume()
            let window = PaymentService.shared.settings(in: modelContext).volumeDoubleWindow
            volume.start(window: max(0.45, min(1.4, window)))
            PaymentHaptics.soft()
        }
        .onDisappear {
            dismissTask?.cancel()
            volume.stop()
        }
    }

    private var dismissDrag: some Gesture {
        DragGesture(minimumDistance: 24, coordinateSpace: .local)
            .onChanged { value in
                guard canInteractAmount else { return }
                // Only dismissive downward swipe (not fighting amount switcher on the right).
                if value.startLocation.x < UIScreen.main.bounds.width - 100 {
                    dragOffset = max(0, value.translation.height)
                }
            }
            .onEnded { value in
                guard canInteractAmount else {
                    dragOffset = 0
                    return
                }
                if value.translation.height > 120, value.startLocation.x < UIScreen.main.bounds.width - 100 {
                    PaymentHaptics.warning()
                    forceClose()
                } else {
                    withAnimation(.spring(response: 0.35, dampingFraction: 0.82)) {
                        dragOffset = 0
                    }
                }
            }
    }

    private var ambientGlow: some View {
        ZStack {
            Circle()
                .fill(glowColor.opacity(0.28))
                .frame(width: 300, height: 300)
                .blur(radius: 70)
                .scaleEffect(pulse ? 1.18 : 0.88)
                .offset(y: -30)

            if phase == .success {
                Circle()
                    .fill(TimepayTheme.success.opacity(0.18))
                    .frame(width: 420, height: 420)
                    .blur(radius: 50)
                    .scaleEffect(successBurst ? 1.2 : 0.4)
                    .opacity(successBurst ? 0.35 : 0.8)
            }

            if phase == .cancelled {
                Circle()
                    .fill(TimepayTheme.danger.opacity(cancelFlash ? 0.45 : 0.2))
                    .frame(width: 380, height: 380)
                    .blur(radius: 40)
                    .scaleEffect(cancelFlash ? 1.25 : 0.7)
            }
        }
        .allowsHitTesting(false)
    }

    private var glowColor: Color {
        switch phase {
        case .success: return TimepayTheme.success
        case .cancelled, .failed: return TimepayTheme.danger
        default: return TimepayTheme.accentBlue
        }
    }

    private var heroOrb: some View {
        ZStack {
            if phase == .success {
                ForEach(0..<3, id: \.self) { i in
                    Circle()
                        .strokeBorder(TimepayTheme.success.opacity(0.45 - Double(i) * 0.12), lineWidth: 2)
                        .frame(width: 150, height: 150)
                        .scaleEffect(ringExpand + CGFloat(i) * 0.22)
                        .opacity(ringOpacity * (1 - Double(i) * 0.25))
                }

                ForEach(0..<8, id: \.self) { i in
                    Circle()
                        .fill(TimepayTheme.success.opacity(sparkle ? 0.9 : 0.2))
                        .frame(width: 6, height: 6)
                        .offset(y: sparkle ? -110 : -50)
                        .rotationEffect(.degrees(Double(i) * 45))
                        .opacity(sparkle ? 0 : 1)
                }
            }

            if phase != .success {
                Circle()
                    .strokeBorder(Color.white.opacity(0.12), lineWidth: 1)
                    .frame(width: 168, height: 168)
                    .scaleEffect(ring ? 1.06 : 0.94)
                    .opacity(ring ? 0.3 : 0.75)
            }

            Circle()
                .fill(.ultraThinMaterial)
                .frame(width: 136, height: 136)
                .overlay {
                    Circle()
                        .strokeBorder(orbStroke, lineWidth: 1.4)
                }
                .shadow(color: orbShadow.opacity(0.55), radius: phase == .success || phase == .cancelled ? 28 : 16)

            Group {
                if phase == .success {
                    Image(systemName: "checkmark")
                        .font(.system(size: 52, weight: .bold))
                        .foregroundStyle(TimepayTheme.success)
                        .scaleEffect(checkScale)
                        .opacity(checkOpacity)
                } else if phase == .cancelled {
                    Image(systemName: "xmark")
                        .font(.system(size: 48, weight: .bold))
                        .foregroundStyle(TimepayTheme.danger)
                        .scaleEffect(cancelFlash ? 1.15 : 0.7)
                        .opacity(cancelFlash ? 1 : 0.4)
                } else {
                    Image(systemName: phaseIcon)
                        .font(.system(size: 44, weight: .medium))
                        .foregroundStyle(.white)
                        .symbolEffect(.pulse, isActive: phase == .awaitVolume)
                }
            }
        }
        .frame(height: 220)
    }

    private var titleText: String {
        switch phase {
        case .awaitVolume: return "Bereit"
        case .authenticating: return "Face ID"
        case .processing: return "Zahlung…"
        case .success: return "Bezahlt"
        case .cancelled: return "Stop"
        case .failed: return "Abgelehnt"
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

    private var orbStroke: AnyShapeStyle {
        switch phase {
        case .success: return AnyShapeStyle(TimepayTheme.success.opacity(0.75))
        case .cancelled, .failed: return AnyShapeStyle(TimepayTheme.danger.opacity(0.85))
        default: return AnyShapeStyle(TimepayTheme.glassStrokeGradient)
        }
    }

    private var orbShadow: Color {
        switch phase {
        case .success: return TimepayTheme.success
        case .cancelled, .failed: return TimepayTheme.danger
        default: return TimepayTheme.accentBlue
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

    private func bindVolume() {
        volume.onEvent = { event in
            guard phase == .awaitVolume else { return }
            switch event {
            case .doubleVolumeUp:
                PaymentHaptics.rigid()
                Task { await confirmPay() }
            case .doubleVolumeDown:
                cancelPay()
            }
        }
    }

    @MainActor
    private func confirmPay() async {
        PaymentHaptics.medium()
        phase = .authenticating
        volume.stop()
        let ok = await BiometricAuth.authorizePayment()
        guard ok else {
            PaymentHaptics.error()
            phase = .failed("Face ID abgebrochen")
            return
        }
        PaymentHaptics.light()
        withAnimation(.easeInOut(duration: 0.2)) {
            phase = .processing
        }
        let payMinutes = minutes
        let request = PaymentRequest(
            amountMinutes: payMinutes,
            requestId: UUID().uuidString,
            source: .appIntent
        )
        let result = PaymentService.shared.attemptPayment(request, in: modelContext)
        if result.success {
            ActiveSessionStore.shared.start(minutes: payMinutes)
            await playSuccessSequence()
            try? await Task.sleep(nanoseconds: 1_200_000_000)
            PaymentHaptics.soft()
            let opensUnlock = PaymentService.shared.settings(in: modelContext).opensUnlockShortcut
            if opensUnlock {
                let launch = PaymentService.shared.openUnlockShortcut(forMinutes: payMinutes, in: modelContext)
                if launch == .missingName {
                    phase = .failed("Unlock-Kurzbefehl fehlt — unter Konto eintragen.")
                    PaymentHaptics.error()
                    return
                }
                scheduleExitToHome(after: 1.6)
            } else {
                // Unlock läuft in der NFC-/Shortcuts-Automation — kein zweites Öffnen von Shortcuts.
                scheduleExitToHome(after: 0.55)
            }
        } else {
            PaymentHaptics.error()
            if PaymentService.shared.settings(in: modelContext).soundEnabled {
                PaymentSoundPlayer.shared.playDecline()
            }
            phase = .failed(result.message)
        }
    }

    @MainActor
    private func playSuccessSequence() async {
        PaymentHaptics.medium()
        withAnimation(.spring(response: 0.42, dampingFraction: 0.78)) {
            phase = .success
            successBurst = true
            ringExpand = 1.15
            ringOpacity = 0.9
        }
        try? await Task.sleep(nanoseconds: 120_000_000)
        withAnimation(.spring(response: 0.38, dampingFraction: 0.62)) {
            checkScale = 1.0
            checkOpacity = 1
            sparkle = true
            ringExpand = 1.55
        }
        PaymentHaptics.success()
        if PaymentService.shared.settings(in: modelContext).soundEnabled {
            PaymentSoundPlayer.shared.playSuccess()
        }
        try? await Task.sleep(nanoseconds: 220_000_000)
        PaymentHaptics.soft()
        try? await Task.sleep(nanoseconds: 1_050_000_000)
    }

    private func cancelPay() {
        volume.stop()
        PaymentHaptics.error()
        if PaymentService.shared.settings(in: modelContext).soundEnabled {
            PaymentSoundPlayer.shared.playCancel()
        }
        withAnimation(.easeOut(duration: 0.08)) {
            phase = .cancelled
            cancelFlash = true
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) {
            PaymentHaptics.rigid()
        }
        scheduleAutoClose(after: 0.42)
    }

    private func restartAwait() {
        dismissTask?.cancel()
        withAnimation {
            phase = .awaitVolume
            successBurst = false
            checkScale = 0.2
            checkOpacity = 0
            ringExpand = 0.6
            ringOpacity = 0
            sparkle = false
        }
        bindVolume()
        volume.start()
    }

    private func forceClose() {
        dismissTask?.cancel()
        volume.stop()
        onFinished()
    }

    private func scheduleAutoClose(after seconds: Double) {
        dismissTask?.cancel()
        dismissTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000))
            guard !Task.isCancelled else { return }
            volume.stop()
            onFinished()
        }
    }

    private func scheduleExitToHome(after seconds: Double) {
        dismissTask?.cancel()
        dismissTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000))
            guard !Task.isCancelled else { return }
            volume.stop()
            onFinished()
            AppHomeExit.leaveToHomeScreen()
        }
    }
}
