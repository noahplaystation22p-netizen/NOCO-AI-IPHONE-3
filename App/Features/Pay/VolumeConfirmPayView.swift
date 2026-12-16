import SwiftUI
import UIKit

/// NFC/Shortcuts → Volume↑↑ → Face ID → debit → success burst + unlock.
struct VolumeConfirmPayView: View {
    let initialMinutes: Int
    var onFinished: () -> Void

    @Environment(\.modelContext) private var modelContext
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @StateObject private var volume = VolumeButtonMonitor()
    @State private var minutes: Int
    @State private var phase: Phase = .preparing
    @State private var cancelFlash = false
    @State private var dismissTask: Task<Void, Never>?
    @State private var dragOffset: CGFloat = 0
    @State private var coolingPending: PendingCoolingPayment?
    @State private var coolingTick = Date()
    @State private var payLockUntil: Date?
    @State private var payLockLabel = ""
    @State private var titleBounce: CGFloat = 1
    @State private var contentOpacity: Double = 1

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
        case payLock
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

    private var payLockRemaining: Int {
        guard let until = payLockUntil else { return 0 }
        return max(0, Int(ceil(until.timeIntervalSince(coolingTick))))
    }

    private var balanceAfterPay: Int {
        max(0, PaymentService.shared.balance(in: modelContext) - minutes)
    }

    private var openQuestSummary: (mustDo: Int, required: Int, total: Int) {
        QuestPaymentGate.openQuestSummary(in: modelContext)
    }

    var body: some View {
        ZStack {
            ZStack {
                backgroundWash
                    .ignoresSafeArea()
                    .animation(reduceMotion ? nil : TimepayMotion.phase, value: phase)
                Rectangle()
                    .fill(.ultraThinMaterial)
                    .ignoresSafeArea()
                    .opacity(phase == .cancelled ? 0.12 : 0.32)
            }

            VStack(spacing: 22) {
                Capsule()
                    .fill(Color.white.opacity(0.28))
                    .frame(width: 40, height: 5)
                    .padding(.top, 10)
                    .opacity(canInteractAmount ? 1 : 0)
                    .animation(reduceMotion ? nil : TimepayMotion.snappy, value: canInteractAmount)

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

                if openQuestSummary.total > 0 && (phase == .awaitVolume || phase == .preparing) {
                    Button {
                        PaymentHaptics.warning()
                        PaymentRouter.shared.requestQuestsTab()
                        forceClose()
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: openQuestSummary.mustDo > 0 ? "exclamationmark.lock.fill" : "checklist")
                                .font(.system(size: 13, weight: .bold))
                            Text(openQuestSummary.mustDo > 0
                                 ? (openQuestSummary.mustDo == 1 ? "1× Unbedingt offen" : "\(openQuestSummary.mustDo)× Unbedingt offen")
                                 : (openQuestSummary.required == 1 ? "1 Quest offen" : "\(openQuestSummary.required) Quests offen"))
                                .font(.system(size: 13, weight: .bold, design: .rounded))
                            Spacer(minLength: 4)
                            Text("Zu Quests")
                                .font(.system(size: 12, weight: .semibold, design: .rounded))
                                .opacity(0.9)
                            Image(systemName: "chevron.right")
                                .font(.system(size: 11, weight: .bold))
                        }
                        .foregroundStyle(.white)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)
                        .background(
                            LinearGradient(
                                colors: openQuestSummary.mustDo > 0
                                    ? [Color.orange.opacity(0.9), Color.red.opacity(0.7)]
                                    : [TimepayTheme.accentCyan.opacity(0.8), TimepayTheme.accentBlue.opacity(0.7)],
                                startPoint: .leading,
                                endPoint: .trailing
                            ),
                            in: Capsule()
                        )
                        .padding(.horizontal, 20)
                    }
                    .buttonStyle(.plain)
                }

                // Keep hero high so Face ID sheet doesn't cover the morph.
                Spacer(minLength: 8)
                    .frame(maxHeight: 28)

                PayMorphOrb(kind: orbKind, reduceMotion: reduceMotion)
                    .animation(reduceMotion ? nil : TimepayMotion.hero, value: orbKind)

                Text(titleText)
                    .font(.system(size: phase == .success ? 28 : 30, weight: .bold, design: .rounded))
                    .foregroundStyle(titleGradient)
                    .multilineTextAlignment(.center)
                    .contentTransition(.opacity)
                    .scaleEffect(titleBounce)
                    .animation(reduceMotion ? nil : TimepayMotion.phase, value: phase)

                if phase == .payLock {
                    VStack(spacing: 12) {
                        Text(PaymentService.lockLabel(payLockRemaining))
                            .font(.system(size: 40, weight: .bold, design: .rounded).monospacedDigit())
                            .foregroundStyle(Color.orange)
                            .contentTransition(.numericText())
                        Text(payLockLabel.isEmpty ? "Zahlungssperre" : payLockLabel)
                            .font(.system(size: 14, weight: .semibold, design: .rounded))
                            .foregroundStyle(TimepayTheme.textSecondary)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 24)
                        Text("Gilt für NFC, Kurzbefehle und In-App.")
                            .font(.system(size: 12, weight: .medium, design: .rounded))
                            .foregroundStyle(TimepayTheme.textSecondary.opacity(0.85))
                    }
                    .onReceive(Timer.publish(every: 0.25, on: .main, in: .common).autoconnect()) { date in
                        coolingTick = date
                        if payLockRemaining <= 0 {
                            payLockUntil = nil
                            Task { await runPreparing() }
                        }
                    }
                }

                if phase == .awaitVolume {
                    VStack(spacing: 14) {
                        Text("\(minutes) Min")
                            .font(.system(size: 44, weight: .bold, design: .rounded).monospacedDigit())
                            .foregroundStyle(
                                LinearGradient(
                                    colors: [TimepayTheme.accentCyan, TimepayTheme.accentBlueSoft],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                            .contentTransition(.numericText())
                            .animation(reduceMotion ? nil : TimepayMotion.snappy, value: minutes)
                        Text("danach \(balanceAfterPay) Min")
                            .font(.system(size: 13, weight: .medium, design: .rounded))
                            .foregroundStyle(.white.opacity(0.55))
                            .contentTransition(.numericText())

                        HStack(spacing: 10) {
                            volumeHint(symbol: "↑↑", label: "zahlen")
                            volumeHint(symbol: "↓↓", label: "stopp")
                        }
                        .padding(.top, 4)
                    }
                    .opacity(contentOpacity)
                    .transition(.asymmetric(
                        insertion: .opacity.combined(with: .scale(scale: 0.94)).combined(with: .move(edge: .bottom)),
                        removal: .opacity.combined(with: .scale(scale: 0.96))
                    ))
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
                        Text("\(coolingPending?.amountMinutes ?? minutes) Min bereit")
                            .font(.system(size: 16, weight: .semibold, design: .rounded))
                            .foregroundStyle(TimepayTheme.success)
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
                        Button("Abbrechen") {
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

                if phase == .success {
                    Text("\(minutes) Min freigeschaltet")
                        .font(.system(size: 15, weight: .semibold, design: .rounded))
                        .foregroundStyle(
                            LinearGradient(
                                colors: [TimepayTheme.success, TimepayTheme.accentCyan],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .transition(.opacity.combined(with: .scale(scale: 0.9)).combined(with: .offset(y: 8)))
                }

                if phase == .cancelled {
                    Text("Abgebrochen")
                        .font(.system(size: 16, weight: .bold, design: .rounded))
                        .foregroundStyle(TimepayTheme.danger)
                        .scaleEffect(cancelFlash ? 1.1 : 0.9)
                        .animation(reduceMotion ? nil : TimepayMotion.press, value: cancelFlash)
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
                        AmountHoldSwitcher(minutes: $minutes, enabled: true, compact: false)
                            .transition(.scale.combined(with: .opacity))
                    }
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 36)
                .animation(reduceMotion ? nil : TimepayMotion.snappy, value: phase)
            }
            .offset(y: dragOffset)
        }
        .simultaneousGesture(dismissDrag)
        .onAppear {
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
        .onChange(of: phase) { _, new in
            bounceTitle()
            if case .failed = new { return }
            if new != .cancelled { PaymentHaptics.morph() }
        }
        .onDisappear {
            dismissTask?.cancel()
            volume.stop()
        }
    }

    private var backgroundWash: some View {
        LinearGradient(
            colors: {
                switch phase {
                case .success:
                    return [
                        Color.black,
                        TimepayTheme.success.opacity(0.22),
                        Color.black
                    ]
                case .cancelled, .failed:
                    return [
                        TimepayTheme.danger.opacity(0.45),
                        Color.black,
                        Color.black
                    ]
                case .authenticating, .processing:
                    return [
                        Color.black,
                        TimepayTheme.accentBlue.opacity(0.28),
                        Color.black
                    ]
                case .payLock:
                    return [
                        Color.black,
                        Color.orange.opacity(0.22),
                        Color.black
                    ]
                case .cooling, .coolingReady:
                    return [
                        Color.black,
                        TimepayTheme.accentCyan.opacity(0.18),
                        Color.black
                    ]
                default:
                    return [Color.black, Color.black.opacity(0.92), Color.black]
                }
            }(),
            startPoint: .top,
            endPoint: .bottom
        )
    }

    private var orbKind: PayMorphOrb.Kind {
        switch phase {
        case .preparing: return .preparing
        case .payLock: return .cooling
        case .awaitVolume: return .ready
        case .cooling: return .cooling
        case .coolingReady: return .coolingReady
        case .authenticating, .processing: return .faceID
        case .success: return .success
        case .cancelled: return .cancelled
        case .failed: return .failed
        }
    }

    private var titleGradient: AnyShapeStyle {
        switch phase {
        case .success:
            return AnyShapeStyle(LinearGradient(
                colors: [TimepayTheme.success, TimepayTheme.accentCyan],
                startPoint: .leading,
                endPoint: .trailing
            ))
        case .cancelled, .failed:
            return AnyShapeStyle(TimepayTheme.danger)
        default:
            return AnyShapeStyle(Color.white)
        }
    }

    private func bounceTitle() {
        guard !reduceMotion else { return }
        withAnimation(TimepayMotion.press) { titleBounce = 1.06 }
        withAnimation(TimepayMotion.settle) { titleBounce = 1.0 }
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

    private var titleText: String {
        switch phase {
        case .preparing: return "TIMEPAY"
        case .payLock: return "Warten"
        case .awaitVolume: return "Bereit"
        case .cooling: return "Cooling"
        case .coolingReady: return "Bereit"
        case .authenticating, .processing: return "Face ID"
        case .success: return "Fertig"
        case .cancelled: return "Stop"
        case .failed: return "Abgelehnt"
        }
    }

    private func volumeHint(symbol: String, label: String) -> some View {
        HStack(spacing: 6) {
            Text(symbol)
                .font(.system(size: 15, weight: .bold, design: .rounded))
            Text(label)
                .font(.system(size: 13, weight: .semibold, design: .rounded))
        }
        .foregroundStyle(.white.opacity(0.88))
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(.ultraThinMaterial, in: Capsule())
        .overlay(
            Capsule().strokeBorder(
                LinearGradient(
                    colors: [Color.white.opacity(0.28), Color.white.opacity(0.06)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                ),
                lineWidth: 1
            )
        )
    }

    private func bindVolume() {
        volume.onEvent = { event in
            guard phase == .awaitVolume else { return }
            switch event {
            case .doubleVolumeUp:
                PaymentHaptics.confirmTap()
                Task { await confirmPay() }
            case .doubleVolumeDown:
                cancelPay()
            }
        }
    }

    @MainActor
    private func runPreparing() async {
        phase = .preparing
        try? await Task.sleep(nanoseconds: reduceMotion ? 250_000_000 : 550_000_000)
        if enterPayLockIfNeeded() { return }
        withAnimation(reduceMotion ? nil : TimepayMotion.hero) {
            phase = .awaitVolume
        }
        bindVolume()
        let window = PaymentService.shared.settings(in: modelContext).volumeDoubleWindow
        volume.start(window: max(0.45, min(1.4, window)))
    }

    /// Fixed cooldown + adaptive lock — show countdown on the pay screen.
    @MainActor
    @discardableResult
    private func enterPayLockIfNeeded() -> Bool {
        let gate = PaymentAuthorization.evaluatePayout(
            amountMinutes: minutes,
            in: modelContext,
            ignoreCooling: true
        )
        guard let block = gate.block else { return false }
        let until: Date?
        let label: String
        switch block {
        case .paymentCooldown(let date):
            until = date
            label = "Fester Cooldown"
        case .adaptivePayLock(let date, let stage):
            until = date
            label = "Adaptive Sperre · Stufe \(stage)"
        default:
            return false
        }
        guard let until, until.timeIntervalSinceNow > 0.4 else { return false }
        volume.stop()
        payLockUntil = until
        payLockLabel = label
        coolingTick = Date()
        withAnimation(reduceMotion ? nil : TimepayMotion.hero) {
            phase = .payLock
        }
        return true
    }

    @MainActor
    private func confirmPay() async {
        PaymentHaptics.medium()
        volume.stop()
        withAnimation(reduceMotion ? nil : TimepayMotion.snappy) {
            contentOpacity = 0.35
        }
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
            case .paymentCooldown(let date):
                payLockUntil = date
                payLockLabel = "Fester Cooldown"
                coolingTick = Date()
                withAnimation(reduceMotion ? nil : TimepayMotion.snappy) {
                    phase = .payLock
                }
                PaymentHaptics.warning()
                return
            case .adaptivePayLock(let date, let stage):
                payLockUntil = date
                payLockLabel = "Adaptive Sperre · Stufe \(stage)"
                coolingTick = Date()
                withAnimation(reduceMotion ? nil : TimepayMotion.snappy) {
                    phase = .payLock
                }
                PaymentHaptics.warning()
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
        withAnimation(reduceMotion ? nil : TimepayMotion.hero) {
            phase = waitSeconds <= 0 ? .coolingReady : .cooling
            contentOpacity = 1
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
        withAnimation(reduceMotion ? nil : TimepayMotion.hero) {
            phase = .coolingReady
        }
        PaymentFeedback.success(playSound: true)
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
        withAnimation(reduceMotion ? nil : TimepayMotion.hero) { phase = .authenticating }
        let ok = await BiometricAuth.authorizePayment()
        guard ok else {
            PaymentHaptics.error()
            withAnimation(reduceMotion ? nil : TimepayMotion.snappy) {
                phase = .failed("Face ID abgebrochen")
            }
            return
        }
        PaymentHaptics.light()
        withAnimation(reduceMotion ? nil : TimepayMotion.phase) {
            phase = .processing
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
            await playSuccessSequence()
            try? await Task.sleep(nanoseconds: reduceMotion ? 350_000_000 : 900_000_000)
            let settings = PaymentService.shared.settings(in: modelContext)
            let opensUnlock = settings.opensUnlockShortcut
            if opensUnlock {
                let launch = PaymentService.shared.openUnlockShortcut(forMinutes: payMinutes, in: modelContext)
                if launch == .missingName {
                    phase = .failed("Unlock-Kurzbefehl fehlt — unter Konto eintragen.")
                    PaymentHaptics.error()
                    return
                }
                scheduleAutoClose(after: 1.35)
            } else {
                let dest = PostPayDestination(rawValue: settings.postPayDestination) ?? .stay
                if dest == .stay || cooled {
                    PayVolumeCoordinator.restoreIfNeeded(force: true)
                    scheduleAutoClose(after: 1.05)
                } else {
                    // Soft start for TikTok / Instagram / YouTube via public MPVolumeView.
                    PayVolumeCoordinator.applyQuietForSocialApp()
                    scheduleExitToHome(after: 0.45)
                }
            }
        } else {
            PaymentHaptics.error()
            if PaymentService.shared.settings(in: modelContext).soundEnabled {
                PaymentSoundPlayer.shared.playDecline()
            }
            withAnimation(reduceMotion ? nil : TimepayMotion.snappy) {
                phase = .failed(result.message)
            }
        }
    }

    @MainActor
    private func playSuccessSequence() async {
        // Brief hold on Face ID so the replace morph feels intentional.
        if !reduceMotion {
            try? await Task.sleep(nanoseconds: 120_000_000)
        }
        withAnimation(reduceMotion ? nil : TimepayMotion.hero) {
            phase = .success
        }
        PaymentFeedback.success(playSound: true)
        if PaymentService.shared.settings(in: modelContext).soundEnabled {
            PaymentSoundPlayer.shared.playSuccess()
        }
        if !reduceMotion {
            try? await Task.sleep(nanoseconds: 650_000_000)
        }
    }

    private func cancelPay() {
        volume.stop()
        PayVolumeCoordinator.restoreIfNeeded(force: true)
        PaymentHaptics.error()
        if PaymentService.shared.settings(in: modelContext).soundEnabled {
            PaymentSoundPlayer.shared.playCancel()
        }
        withAnimation(reduceMotion ? nil : TimepayMotion.press) {
            phase = .cancelled
            cancelFlash = true
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
            PaymentHaptics.rigid()
        }
        scheduleAutoClose(after: 0.42)
    }

    private func restartAwait() {
        dismissTask?.cancel()
        withAnimation(reduceMotion ? nil : TimepayMotion.hero) {
            phase = .awaitVolume
            cancelFlash = false
            contentOpacity = 1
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
            Text("\(pending.amountMinutes) Min reserviert")
                .font(.system(size: 16, weight: .semibold, design: .rounded))
                .foregroundStyle(.white.opacity(0.9))

            ZStack {
                Circle()
                    .stroke(Color.white.opacity(0.1), lineWidth: 10)
                    .frame(width: 168, height: 168)

                Circle()
                    .trim(from: 0, to: progress)
                    .stroke(
                        AngularGradient(
                            colors: [
                                TimepayTheme.accentCyan,
                                TimepayTheme.accentBlue,
                                TimepayTheme.accentBlueSoft,
                                TimepayTheme.accentCyan
                            ],
                            center: .center
                        ),
                        style: StrokeStyle(lineWidth: 10, lineCap: .round)
                    )
                    .frame(width: 168, height: 168)
                    .rotationEffect(.degrees(-90))
                    .shadow(color: TimepayTheme.accentCyan.opacity(0.35), radius: 8)
                    .animation(reduceMotion ? nil : .linear(duration: 0.05), value: progress)

                VStack(spacing: 4) {
                    Text(timeLabel)
                        .font(.system(size: 40, weight: .bold, design: .rounded).monospacedDigit())
                        .foregroundStyle(
                            LinearGradient(
                                colors: [TimepayTheme.accentCyan, TimepayTheme.accentBlueSoft],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                        .contentTransition(.numericText())
                    MorphingSymbol(systemName: "hourglass", size: 14, tint: TimepayTheme.textSecondary, bounce: false)
                }
            }
            .padding(.vertical, 4)
            .scaleEffect(reduceMotion ? 1 : 1 + (1 - progress) * 0.02)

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
