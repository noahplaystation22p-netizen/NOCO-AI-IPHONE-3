import SwiftUI
import UIKit

/// NFC/Shortcuts → Volume↑↑ → Face ID → debit → success burst + unlock.
struct VolumeConfirmPayView: View {
    let initialMinutes: Int
    var onFinished: () -> Void

    @Environment(\.modelContext) private var modelContext
    @StateObject private var volume = VolumeButtonMonitor()
    @State private var minutes: Int
    @State private var phase: Phase = .preparing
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
    @State private var processStatus = "Zahlung wird verarbeitet …"
    @State private var processProgress: CGFloat = 0
    @State private var coolingPending: PendingCoolingPayment?
    @State private var coolingTick = Date()

    init(minutes: Int, onFinished: @escaping () -> Void) {
        self.initialMinutes = minutes
        self.onFinished = onFinished
        // Keep 1 / 5 / 10 for Unlock-Kurzbefehle; never silently collapse other values to 1.
        _minutes = State(initialValue: Self.snapPayMinutes(minutes))
    }

    private static func snapPayMinutes(_ value: Int) -> Int {
        switch value {
        case 10: return 10
        case 5: return 5
        case 1: return 1
        default:
            if value >= 8 { return 10 }
            if value >= 3 { return 5 }
            return 1
        }
    }

    enum Phase: Equatable {
        case preparing
        case awaitVolume
        case cooling
        case coolingReady
        case authenticating
        case processing
        case success
        case cancelled
        case failed(String)
    }

    private var canInteractAmount: Bool { phase == .awaitVolume }

    private var balanceAfterPay: Int {
        max(0, PaymentService.shared.balance(in: modelContext) - minutes)
    }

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

                if phase == .preparing {
                    Text("Zahlung wird vorbereitet …")
                        .font(.system(size: 16, weight: .medium, design: .rounded))
                        .foregroundStyle(TimepayTheme.textSecondary)
                        .transition(.opacity)
                }

                if phase == .awaitVolume {
                    VStack(spacing: 12) {
                        Text("Du bezahlst")
                            .font(.system(size: 15, weight: .semibold, design: .rounded))
                            .foregroundStyle(TimepayTheme.textSecondary)
                        Text("\(minutes) Minute\(minutes == 1 ? "" : "n")")
                            .font(.system(size: 34, weight: .bold, design: .rounded))
                            .foregroundStyle(TimepayTheme.accentCyan)
                            .contentTransition(.numericText())
                            .animation(TimepayMotion.snappy, value: minutes)
                        Text("Dein neues Guthaben: \(balanceAfterPay) Minuten")
                            .font(.system(size: 14, weight: .medium, design: .rounded))
                            .foregroundStyle(.white.opacity(0.7))
                            .contentTransition(.numericText())
                            .animation(TimepayMotion.snappy, value: minutes)

                        instructionPill(icon: "speaker.plus.fill", text: "Zweimal Lauter → bezahlen")
                        instructionPill(icon: "speaker.minus.fill", text: "Zweimal Leiser → abbrechen")
                        Text("Nach unten wischen zum Schließen")
                            .font(.system(size: 12, weight: .medium, design: .rounded))
                            .foregroundStyle(.white.opacity(0.45))
                    }
                    .transition(.opacity.combined(with: .move(edge: .bottom)))
                }

                if phase == .cooling, let pending = coolingPending {
                    CoolingCountdownPanel(
                        pending: pending,
                        tick: coolingTick,
                        onReady: { promoteCoolingReady() },
                        onCancel: {
                            _ = PaymentService.shared.cancelCoolingReservation(pending, in: modelContext)
                            coolingPending = nil
                            cancelPay()
                        }
                    )
                    .onReceive(Timer.publish(every: 0.05, on: .main, in: .common).autoconnect()) { date in
                        coolingTick = date
                        if pending.isReady { promoteCoolingReady() }
                    }
                }

                if phase == .coolingReady {
                    VStack(spacing: 14) {
                        Text("Cooling vorbei")
                            .font(.system(size: 18, weight: .bold, design: .rounded))
                            .foregroundStyle(TimepayTheme.success)
                        Text("\(coolingPending?.amountMinutes ?? minutes) Min bereit — tippe, wenn du zahlen willst. Die App bleibt offen.")
                            .font(.system(size: 14, weight: .medium, design: .rounded))
                            .foregroundStyle(TimepayTheme.textSecondary)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 12)
                        Button {
                            Task { await finishCooledPay() }
                        } label: {
                            Text("Jetzt bezahlen")
                                .font(.system(size: 17, weight: .bold, design: .rounded))
                                .foregroundStyle(.black)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 16)
                                .background(TimepayTheme.accentCyan, in: Capsule())
                        }
                        .buttonStyle(GlassPrimaryButtonStyle())
                        .padding(.horizontal, 28)
                        Button("Zahlung abbrechen") {
                            if let pending = coolingPending {
                                _ = PaymentService.shared.cancelCoolingReservation(pending, in: modelContext)
                            }
                            coolingPending = nil
                            cancelPay()
                        }
                        .font(.system(size: 14, weight: .semibold, design: .rounded))
                        .foregroundStyle(TimepayTheme.danger)
                    }
                }

                if phase == .authenticating {
                    Text("Identität bestätigen")
                        .font(.system(size: 16, weight: .semibold, design: .rounded))
                        .foregroundStyle(TimepayTheme.textSecondary)
                        .transition(.opacity)
                }

                if phase == .processing {
                    VStack(spacing: 14) {
                        ProgressView(value: processProgress)
                            .tint(TimepayTheme.accentCyan)
                            .frame(width: 160)
                        Text(processStatus)
                            .font(.system(size: 15, weight: .medium, design: .rounded))
                            .foregroundStyle(TimepayTheme.textSecondary)
                            .contentTransition(.opacity)
                            .animation(.easeInOut(duration: 0.25), value: processStatus)
                    }
                    .transition(.opacity)
                }

                if phase == .success {
                    VStack(spacing: 6) {
                        Text("\(minutes) Minuten wurden bezahlt.")
                            .font(.system(size: 16, weight: .semibold, design: .rounded))
                            .foregroundStyle(TimepayTheme.success)
                        Text("Viel Spaß!")
                            .font(.system(size: 14, weight: .medium, design: .rounded))
                            .foregroundStyle(.white.opacity(0.7))
                    }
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

                    if phase == .awaitVolume {
                        AmountHoldSwitcher(minutes: $minutes, enabled: true)
                            .transition(.scale.combined(with: .opacity))
                    }
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 36)
                .animation(TimepayMotion.snappy, value: phase)
            }
            .offset(y: dragOffset)
        }
        .simultaneousGesture(dismissDrag)
        .onAppear {
            withAnimation(.easeInOut(duration: 1.8).repeatForever(autoreverses: true)) {
                pulse = true
                ring = true
            }
            PaymentHaptics.soft()
            PaymentService.shared.reconcileCoolingReservations(in: modelContext)
            if let active = PaymentAuthorization.activeReservation(in: modelContext) {
                minutes = Self.snapPayMinutes(active.amountMinutes)
                coolingPending = active
                enterCoolingPhase(waitSeconds: active.isReady ? 0 : max(1, Int(active.readyAt - Date().timeIntervalSince1970)))
            } else {
                Task { await runPreparing() }
            }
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
                    withAnimation(TimepayMotion.settle) {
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
                        .symbolEffect(.pulse, isActive: phase == .awaitVolume || phase == .preparing || phase == .processing)
                }
            }
        }
        .frame(height: 220)
    }

    private var titleText: String {
        switch phase {
        case .preparing: return "TIMEPAY"
        case .awaitVolume: return "Bereit"
        case .cooling: return "Cooling"
        case .coolingReady: return "Bereit"
        case .authenticating: return "Face ID"
        case .processing: return "Zahlung"
        case .success: return "ZAHLUNG ERFOLGREICH"
        case .cancelled: return "Stop"
        case .failed: return "Abgelehnt"
        }
    }

    private var phaseIcon: String {
        switch phase {
        case .preparing: return "creditcard.fill"
        case .awaitVolume: return "wave.3.right"
        case .cooling: return "hourglass"
        case .coolingReady: return "checkmark.circle"
        case .authenticating: return "faceid"
        case .processing: return "arrow.triangle.2.circlepath"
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
    private func runPreparing() async {
        phase = .preparing
        try? await Task.sleep(nanoseconds: 700_000_000)
        withAnimation(TimepayMotion.soft) {
            phase = .awaitVolume
        }
        bindVolume()
        let window = PaymentService.shared.settings(in: modelContext).volumeDoubleWindow
        volume.start(window: max(0.45, min(1.4, window)))
    }

    @MainActor
    private func confirmPay() async {
        PaymentHaptics.medium()
        volume.stop()
        let payMinutes = minutes

        // Resume an existing reservation for this amount (e.g. after crash / reopen).
        if let existing = PaymentAuthorization.activeReservation(in: modelContext),
           existing.amountMinutes == payMinutes {
            coolingPending = existing
            enterCoolingPhase(waitSeconds: existing.isReady ? 0 : max(1, Int(existing.readyAt - Date().timeIntervalSince1970)))
            return
        }

        let gate = PaymentAuthorization.evaluatePayout(amountMinutes: payMinutes, in: modelContext)
        if let block = gate.block {
            switch block {
            case .coolingRequired(let wait):
                let started = PaymentService.shared.startCoolingReservation(
                    amountMinutes: payMinutes,
                    waitSeconds: wait,
                    source: .appIntent,
                    in: modelContext
                )
                guard started.ok, let pending = started.pending else {
                    phase = .failed(started.message)
                    PaymentHaptics.error()
                    return
                }
                coolingPending = pending
                enterCoolingPhase(waitSeconds: wait)
                return
            case .reservationActive:
                if let existing = PaymentAuthorization.activeReservation(in: modelContext) {
                    minutes = Self.snapPayMinutes(existing.amountMinutes)
                    coolingPending = existing
                    enterCoolingPhase(waitSeconds: existing.isReady ? 0 : max(1, Int(existing.readyAt - Date().timeIntervalSince1970)))
                    return
                }
                phase = .failed(gate.message)
                PaymentHaptics.error()
                return
            default:
                phase = .failed(gate.message)
                PaymentHaptics.error()
                return
            }
        }

        if gate.coolingWaitSeconds > 0 {
            let started = PaymentService.shared.startCoolingReservation(
                amountMinutes: payMinutes,
                waitSeconds: gate.coolingWaitSeconds,
                source: .appIntent,
                in: modelContext
            )
            guard started.ok, let pending = started.pending else {
                phase = .failed(started.message)
                PaymentHaptics.error()
                return
            }
            coolingPending = pending
            enterCoolingPhase(waitSeconds: gate.coolingWaitSeconds)
            return
        }

        await authorizeAndSettle(payMinutes: payMinutes, cooled: false)
    }

    @MainActor
    private func enterCoolingPhase(waitSeconds: Int) {
        dismissTask?.cancel()
        volume.stop()
        withAnimation(TimepayMotion.soft) {
            phase = waitSeconds <= 0 ? .coolingReady : .cooling
        }
        if waitSeconds <= 0 {
            PaymentHaptics.success()
        } else {
            PaymentHaptics.soft()
        }
    }

    @MainActor
    private func promoteCoolingReady() {
        guard phase == .cooling else { return }
        dismissTask?.cancel()
        volume.stop()
        if let pending = coolingPending, pending.status == "waiting" {
            pending.status = "ready"
            try? modelContext.save()
        }
        withAnimation(TimepayMotion.soft) {
            phase = .coolingReady
        }
        PaymentHaptics.success()
    }

    @MainActor
    private func finishCooledPay() async {
        guard let pending = coolingPending else { return }
        guard pending.isReady else {
            phase = .cooling
            PaymentHaptics.warning()
            return
        }
        await authorizeAndSettle(payMinutes: pending.amountMinutes, cooled: true)
    }

    @MainActor
    private func authorizeAndSettle(payMinutes: Int, cooled: Bool) async {
        withAnimation(TimepayMotion.snappy) { phase = .authenticating }
        let ok = await BiometricAuth.authorizePayment()
        guard ok else {
            PaymentHaptics.error()
            phase = .failed("Face ID abgebrochen")
            return
        }
        PaymentHaptics.light()
        withAnimation(.easeInOut(duration: 0.2)) {
            phase = .processing
            processProgress = 0.15
            processStatus = "Zahlung wird verarbeitet …"
        }
        withAnimation {
            processProgress = 0.45
            processStatus = "Zeitguthaben wird aktualisiert …"
        }

        let result: PaymentResult
        if cooled, let pending = coolingPending {
            result = PaymentService.shared.completeCoolingReservation(pending, in: modelContext)
            if result.success { coolingPending = nil }
        } else {
            let request = PaymentRequest(
                amountMinutes: payMinutes,
                requestId: UUID().uuidString,
                source: .appIntent
            )
            result = PaymentService.shared.attemptPayment(request, in: modelContext)
        }

        if result.success {
            ActiveSessionStore.shared.start(minutes: payMinutes)
            withAnimation {
                processProgress = 0.7
                processStatus = "Transaktion wird bestätigt …"
            }
            try? await Task.sleep(nanoseconds: 350_000_000)
            await playSuccessSequence()
            try? await Task.sleep(nanoseconds: 900_000_000)
            PaymentHaptics.soft()
            let settings = PaymentService.shared.settings(in: modelContext)
            let opensUnlock = settings.opensUnlockShortcut
            if opensUnlock {
                withAnimation {
                    processStatus = "Freischaltung wird vorbereitet …"
                    processProgress = 0.9
                }
                let launch = PaymentService.shared.openUnlockShortcut(forMinutes: payMinutes, in: modelContext)
                if launch == .missingName {
                    phase = .failed("Unlock-Kurzbefehl fehlt — unter Konto eintragen.")
                    PaymentHaptics.error()
                    return
                }
                scheduleAutoClose(after: 1.6)
            } else {
                let dest = PostPayDestination(rawValue: settings.postPayDestination) ?? .stay
                if dest == .stay || cooled {
                    // Stay in TIMEPAY (setting or after Cooling) — only close the pay sheet.
                    scheduleAutoClose(after: 1.15)
                } else {
                    scheduleExitToHome(after: 0.55)
                }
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
        withAnimation(TimepayMotion.soft) {
            phase = .success
            successBurst = true
            ringExpand = 1.15
            ringOpacity = 0.9
        }
        try? await Task.sleep(nanoseconds: 120_000_000)
        withAnimation(TimepayMotion.snappy) {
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
            processProgress = 0
        }
        bindVolume()
        let window = PaymentService.shared.settings(in: modelContext).volumeDoubleWindow
        volume.start(window: max(0.45, min(1.4, window)))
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
            let dest = PaymentService.shared.settings(in: modelContext).postPayDestination
            AppHomeExit.leaveAfterPay(destination: dest)
        }
    }
}

// MARK: - Cooling countdown

private struct CoolingCountdownPanel: View {
    let pending: PendingCoolingPayment
    let tick: Date
    var onReady: () -> Void
    var onCancel: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var total: TimeInterval {
        max(0.001, pending.readyAt - pending.startedAt)
    }

    private var remaining: TimeInterval {
        max(0, pending.readyAt - tick.timeIntervalSince1970)
    }

    private var progress: CGFloat {
        CGFloat(min(1, max(0, 1 - (remaining / total))))
    }

    private var timeLabel: String {
        let secs = Int(ceil(remaining))
        if secs >= 60 {
            return String(format: "%d:%02d", secs / 60, secs % 60)
        }
        return String(format: "0:%02d", secs)
    }

    var body: some View {
        VStack(spacing: 16) {
            Text("Cooling Period")
                .font(.system(size: 18, weight: .bold, design: .rounded))
                .foregroundStyle(.white)
            Text("\(pending.amountMinutes) Min reserviert — danach „Jetzt bezahlen“")
                .font(.system(size: 14, weight: .medium, design: .rounded))
                .foregroundStyle(TimepayTheme.textSecondary)
                .multilineTextAlignment(.center)

            ZStack {
                Circle()
                    .stroke(Color.white.opacity(0.12), lineWidth: 10)
                    .frame(width: 168, height: 168)

                Circle()
                    .trim(from: 0, to: progress)
                    .stroke(
                        AngularGradient(
                            colors: [
                                TimepayTheme.accentCyan,
                                TimepayTheme.accentBlue,
                                TimepayTheme.accentCyan
                            ],
                            center: .center
                        ),
                        style: StrokeStyle(lineWidth: 10, lineCap: .round)
                    )
                    .frame(width: 168, height: 168)
                    .rotationEffect(.degrees(-90))
                    .animation(reduceMotion ? nil : .linear(duration: 0.05), value: progress)

                VStack(spacing: 4) {
                    Text(timeLabel)
                        .font(.system(size: 40, weight: .bold, design: .rounded).monospacedDigit())
                        .foregroundStyle(TimepayTheme.accentCyan)
                        .contentTransition(.numericText())
                    Text("warten")
                        .font(.system(size: 12, weight: .semibold, design: .rounded))
                        .foregroundStyle(TimepayTheme.textSecondary)
                }
            }
            .padding(.vertical, 4)

            Button("Zahlung abbrechen", action: onCancel)
                .font(.system(size: 14, weight: .semibold, design: .rounded))
                .foregroundStyle(TimepayTheme.danger)
                .padding(.top, 4)
        }
        .onChange(of: remaining) { _, value in
            if value <= 0 { onReady() }
        }
    }
}
