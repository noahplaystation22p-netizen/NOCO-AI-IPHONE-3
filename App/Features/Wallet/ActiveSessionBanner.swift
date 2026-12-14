import SwiftUI
import SwiftData

struct ActiveSessionBanner: View {
    var onStornoFeedback: ((String, Bool) -> Void)? = nil
    /// Compact sticky variant for home priority alerts.
    var compact: Bool = false

    @Environment(\.modelContext) private var modelContext
    @ObservedObject private var store = ActiveSessionStore.shared
    @State private var tick = Date()
    @State private var stornoMessage: String?
    @State private var stornoSuccess = false
    @State private var busy = false

    private let timer = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    var body: some View {
        Group {
            if let session = store.session, session.isActive {
                GlassCard(padding: compact ? 14 : 16, corner: compact ? 18 : 22) {
                    VStack(alignment: .leading, spacing: compact ? 10 : 12) {
                        HStack(alignment: .firstTextBaseline) {
                            Circle()
                                .fill(TimepayTheme.success)
                                .frame(width: 8, height: 8)
                                .shadow(color: TimepayTheme.success.opacity(0.7), radius: 4)
                            Text(compact ? "Session" : "Läuft gerade")
                                .font(.system(size: 13, weight: .bold, design: .rounded))
                                .foregroundStyle(TimepayTheme.success)
                            Spacer()
                            Text(timerText(session))
                                .font(.system(size: compact ? 20 : 22, weight: .bold, design: .rounded).monospacedDigit())
                                .foregroundStyle(.white)
                                .contentTransition(.numericText())
                        }

                        Text(statusLine(session))
                            .font(.system(size: 14, weight: .semibold, design: .rounded))
                            .foregroundStyle(.white)

                        if !compact {
                            Text(session.minutesPaid == 1 ? "1 Minute freigeschaltet" : "\(session.minutesPaid) Minuten freigeschaltet")
                                .font(.system(size: 13, weight: .medium, design: .rounded))
                                .foregroundStyle(TimepayTheme.textSecondary)
                        }

                        if let stornoMessage {
                            Text(stornoMessage)
                                .font(.system(size: 13, weight: .semibold, design: .rounded))
                                .foregroundStyle(stornoSuccess ? TimepayTheme.success : TimepayTheme.accentCyan)
                                .transition(.opacity.combined(with: .move(edge: .top)))
                        }

                        Button {
                            Task { await cancelSession() }
                        } label: {
                            HStack {
                                if busy {
                                    ProgressView().tint(.white)
                                } else {
                                    Image(systemName: "xmark.circle.fill")
                                    Text(compact ? "Storno" : "Stornieren")
                                        .font(.system(size: 16, weight: .bold, design: .rounded))
                                }
                            }
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, compact ? 10 : 12)
                            .contentShape(Capsule())
                            .background {
                                Capsule()
                                    .fill(TimepayTheme.danger.opacity(0.85))
                                    .overlay(Capsule().strokeBorder(Color.white.opacity(0.2), lineWidth: 1))
                            }
                        }
                        .buttonStyle(.plain)
                        .contentShape(Capsule())
                        .disabled(busy)

                        if !compact {
                            Text("Restzeit abrunden + Sperr-Kurzbefehl (unter Konto).")
                                .font(.system(size: 11, weight: .medium, design: .rounded))
                                .foregroundStyle(TimepayTheme.textSecondary.opacity(0.85))
                        }
                    }
                }
                .onReceive(timer) { date in
                    tick = date
                    store.reloadFromDefaults()
                }
            }
        }
        .animation(.spring(response: 0.4, dampingFraction: 0.82), value: store.session?.endDate)
    }

    private func statusLine(_ session: ActiveSession) -> String {
        _ = tick
        let remMin = max(0, Int(ceil(session.remaining / 60)))
        if remMin <= 0 {
            return "Gleich vorbei · Storno"
        }
        if remMin == 1 {
            return "Noch 1 Min · Storno möglich"
        }
        return "Noch \(remMin) Min · Storno möglich"
    }

    private func timerText(_ session: ActiveSession) -> String {
        _ = tick
        let rem = max(0, Int(session.remaining))
        let m = rem / 60
        let s = rem % 60
        return String(format: "%d:%02d", m, s)
    }

    @MainActor
    private func cancelSession() async {
        busy = true
        PaymentHaptics.rigid()
        let outcome = await store.cancel(in: modelContext)
        busy = false
        let lockMissing = UserDefaults.standard.bool(forKey: "timepay.lock.missing")
        if lockMissing {
            UserDefaults.standard.set(false, forKey: "timepay.lock.missing")
        }
        withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
            switch outcome {
            case .credited(let mins):
                stornoSuccess = true
                stornoMessage = lockMissing
                    ? "+\(mins) Min — Sperr-Kurzbefehl fehlt (Konto)"
                    : "Storniert · +\(mins) Min gutgeschrieben"
                PaymentHaptics.success()
                onStornoFeedback?(stornoMessage ?? "", true)
            case .tooLittleRemaining:
                stornoSuccess = false
                stornoMessage = lockMissing
                    ? "Gesperrt? Sperr-Kurzbefehl unter Konto setzen"
                    : "Storno: unter 1 Minute – nichts gutzuschreiben"
                PaymentHaptics.warning()
                onStornoFeedback?(stornoMessage ?? "", false)
            case .noSession:
                stornoSuccess = false
                stornoMessage = nil
            }
        }
        if outcome != .noSession {
            try? await Task.sleep(nanoseconds: 2_200_000_000)
            withAnimation { stornoMessage = nil }
        }
    }
}
