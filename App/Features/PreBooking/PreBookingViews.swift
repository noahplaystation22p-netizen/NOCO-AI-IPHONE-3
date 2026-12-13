import SwiftUI
import SwiftData

struct PreBookingHubView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \PreBooking.createdAt, order: .reverse) private var bookings: [PreBooking]
    @State private var showCreate = false
    @State private var redeemTarget: PreBooking?
    @State private var toast = ""

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 16) {
                    Text("Plane Bildschirmzeit im Voraus und spare \(PreBookingPricing.discountPercent) % Minuten.")
                        .font(.system(size: 14, weight: .medium, design: .rounded))
                        .foregroundStyle(TimepayTheme.textSecondary)

                    GlassCard(padding: 14, corner: 18) {
                        HStack {
                            Text("Gesamt gespart")
                                .foregroundStyle(TimepayTheme.textSecondary)
                            Spacer()
                            Text("\(PreBookingService.totalSavings(in: modelContext)) Min")
                                .font(.system(size: 18, weight: .bold, design: .rounded))
                                .foregroundStyle(TimepayTheme.accentCyan)
                        }
                    }

                    Button { showCreate = true } label: {
                        Text("Zeit im Voraus planen")
                            .font(.system(size: 16, weight: .bold, design: .rounded))
                            .foregroundStyle(.black)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                            .background(TimepayTheme.accentCyan, in: Capsule())
                    }
                    .buttonStyle(GlassPrimaryButtonStyle())

                    section("Einlösbar", bookings.filter { $0.status == .redeemable })
                    section("Geplant", bookings.filter { $0.status == .planned })
                    section("Abgeschlossen / verfallen", bookings.filter { [.redeemed, .expired, .failed].contains($0.status) })

                    if !toast.isEmpty {
                        Text(toast)
                            .font(.system(size: 13, weight: .semibold, design: .rounded))
                            .foregroundStyle(TimepayTheme.accentCyan)
                    }
                }
                .padding(20)
            }
            .background(TimepayTheme.backgroundTop.ignoresSafeArea())
            .navigationTitle("PRE-BOOKING")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Fertig") { dismiss() }
                        .foregroundStyle(TimepayTheme.accentCyan)
                }
            }
            .sheet(isPresented: $showCreate) {
                PreBookingCreateView { msg in
                    toast = msg
                    showCreate = false
                }
                .presentationDetents([.large])
            }
            .sheet(item: $redeemTarget) { booking in
                PreBookingRedeemSheet(booking: booking) { msg in
                    toast = msg
                    redeemTarget = nil
                }
                .presentationDetents([.medium, .large])
            }
            .onAppear { PreBookingService.refreshStatuses(in: modelContext) }
        }
        .preferredColorScheme(.dark)
    }

    @ViewBuilder
    private func section(_ title: String, _ items: [PreBooking]) -> some View {
        if !items.isEmpty {
            Text(title)
                .font(.system(size: 13, weight: .bold, design: .rounded))
                .foregroundStyle(TimepayTheme.textSecondary)
            ForEach(items, id: \.id) { booking in
                bookingCard(booking)
            }
        }
    }

    private func bookingCard(_ booking: PreBooking) -> some View {
        GlassCard(padding: 14, corner: 18) {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("\(booking.minutesBooked) Min")
                        .font(.system(size: 17, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                    Spacer()
                    Text(statusLabel(booking.status))
                        .font(.system(size: 11, weight: .bold, design: .rounded))
                        .foregroundStyle(statusColor(booking.status))
                }
                Text(booking.plannedStartDate.formatted(date: .abbreviated, time: .shortened))
                    .font(.system(size: 13, weight: .medium, design: .rounded))
                    .foregroundStyle(TimepayTheme.textSecondary)
                Text("Bezahlt \(booking.paidPriceMinutes) · Rabatt −\(booking.savingsMinutes)")
                    .font(.system(size: 12, weight: .medium, design: .rounded))
                    .foregroundStyle(TimepayTheme.accentCyan)
                if booking.status == .planned {
                    Text(timerInterval: Date()...booking.plannedStartDate, countsDown: true)
                        .font(.system(size: 20, weight: .bold, design: .rounded).monospacedDigit())
                        .foregroundStyle(.white)
                }
                if booking.status == .redeemable {
                    Button { redeemTarget = booking } label: {
                        Text("JETZT EINLÖSEN")
                            .font(.system(size: 14, weight: .bold, design: .rounded))
                            .foregroundStyle(.black)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .background(TimepayTheme.accentCyan, in: Capsule())
                    }
                    .buttonStyle(GlassPrimaryButtonStyle())
                }
                if booking.status == .redeemed, booking.sessionEnd > Date().timeIntervalSince1970 {
                    Text("Läuft bis \(Date(timeIntervalSince1970: booking.sessionEnd).formatted(date: .omitted, time: .shortened))")
                        .font(.system(size: 12, weight: .medium, design: .rounded))
                        .foregroundStyle(TimepayTheme.success)
                    Text(timerInterval: Date()...Date(timeIntervalSince1970: booking.sessionEnd), countsDown: true)
                        .font(.system(size: 22, weight: .bold, design: .rounded).monospacedDigit())
                        .foregroundStyle(TimepayTheme.success)
                }
                if booking.status == .failed, !booking.failureNote.isEmpty {
                    Text(booking.failureNote)
                        .font(.system(size: 12, weight: .medium, design: .rounded))
                        .foregroundStyle(TimepayTheme.danger)
                }
            }
        }
    }

    private func statusLabel(_ s: PreBookingStatus) -> String {
        switch s {
        case .planned: return "GEPLANT"
        case .redeemable: return "EINLÖSBAR"
        case .redeemed: return "EINGELÖST"
        case .expired: return "VERFALLEN"
        case .failed: return "FEHLER"
        }
    }

    private func statusColor(_ s: PreBookingStatus) -> Color {
        switch s {
        case .planned: return TimepayTheme.accentCyan
        case .redeemable: return TimepayTheme.success
        case .redeemed: return TimepayTheme.textSecondary
        case .expired, .failed: return TimepayTheme.danger
        }
    }
}

extension PreBooking: Identifiable {}

struct PreBookingCreateView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    var onDone: (String) -> Void

    @State private var minutes = 60
    @State private var start = Date().addingTimeInterval(PreBookingPricing.minLeadSeconds + 300)
    @State private var step = 0
    @State private var confirmed = false
    @State private var busy = false
    @State private var error = ""

    private var paid: Int { PreBookingPricing.paidPrice(for: minutes) }
    private var savings: Int { max(0, minutes - paid) }

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 16) {
                Text(step == 0 ? "Zeit im Voraus planen" : "Buchung bestätigen")
                    .font(.system(size: 22, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)

                if step == 0 {
                    Text("Plane deine Bildschirmzeit im Voraus und spare dabei TIMEPAY-Minuten.")
                        .font(.system(size: 14, weight: .medium, design: .rounded))
                        .foregroundStyle(TimepayTheme.textSecondary)
                    TimeWheels.IntWheel(
                        title: "Nutzungszeit",
                        value: $minutes,
                        range: PreBookingPricing.minMinutes...240,
                        unit: "Min",
                        step: 10
                    )
                    DatePicker("Start", selection: $start, in: Date().addingTimeInterval(PreBookingPricing.minLeadSeconds)..., displayedComponents: [.date, .hourAndMinute])
                        .tint(TimepayTheme.accentCyan)
                        .foregroundStyle(.white)
                }

                summaryCard

                if step >= 1 {
                    Text("Diese Buchung kann nach Abschluss nicht storniert oder erstattet werden.")
                        .font(.system(size: 13, weight: .semibold, design: .rounded))
                        .foregroundStyle(TimepayTheme.danger)
                    Toggle("Ich verstehe: unwiderruflich", isOn: $confirmed)
                        .tint(TimepayTheme.accentCyan)
                        .foregroundStyle(.white)
                }

                if !error.isEmpty {
                    Text(error).foregroundStyle(TimepayTheme.danger)
                        .font(.system(size: 13, weight: .semibold, design: .rounded))
                }

                Spacer()

                Button { advance() } label: {
                    Text(step == 0 ? "Weiter" : "Mit \(BiometricAuth.biometryLabel) \(paid) Min bezahlen")
                        .font(.system(size: 16, weight: .bold, design: .rounded))
                        .foregroundStyle(.black)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(canGo ? TimepayTheme.accentCyan : Color.white.opacity(0.25), in: Capsule())
                }
                .buttonStyle(GlassPrimaryButtonStyle())
                .disabled(!canGo || busy)

                Button("Abbrechen") { dismiss() }
                    .foregroundStyle(TimepayTheme.textSecondary)
                    .frame(maxWidth: .infinity)
            }
            .padding(22)
            .background(TimepayTheme.backgroundTop.ignoresSafeArea())
            .navigationBarHidden(true)
        }
        .preferredColorScheme(.dark)
    }

    private var summaryCard: some View {
        GlassCard(padding: 14, corner: 18) {
            VStack(alignment: .leading, spacing: 6) {
                Text("Deine Buchung").font(.system(size: 12, weight: .bold, design: .rounded)).foregroundStyle(TimepayTheme.textSecondary)
                Text("\(minutes) Minuten Nutzungszeit").foregroundStyle(.white)
                Text("Normalpreis: \(minutes) Min").foregroundStyle(TimepayTheme.textSecondary)
                Text("Vorbestellerrabatt: −\(savings) Min").foregroundStyle(TimepayTheme.accentCyan)
                Text("Du bezahlst: \(paid) Min")
                    .font(.system(size: 18, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                Text("Start \(start.formatted(date: .abbreviated, time: .shortened)) · Ende \(start.addingTimeInterval(TimeInterval(minutes * 60)).formatted(date: .omitted, time: .shortened))")
                    .font(.system(size: 12, weight: .medium, design: .rounded))
                    .foregroundStyle(TimepayTheme.textSecondary)
            }
        }
    }

    private var canGo: Bool {
        if busy { return false }
        if step == 0 { return PreBookingPricing.validate(minutes: minutes, start: start) == nil }
        return confirmed
    }

    private func advance() {
        if step == 0 {
            if let err = PreBookingPricing.validate(minutes: minutes, start: start) {
                error = err
                return
            }
            error = ""
            step = 1
            PaymentHaptics.medium()
            return
        }
        busy = true
        Task {
            let ok = await BiometricAuth.authorizeSensitive(reason: "PRE-BOOKING für \(paid) Min bestätigen")
            await MainActor.run {
                guard ok else {
                    busy = false
                    error = "Abgebrochen"
                    PaymentHaptics.error()
                    return
                }
                let result = PreBookingService.purchase(minutesBooked: minutes, plannedStart: start, in: modelContext)
                busy = false
                if result.ok {
                    PaymentHaptics.success()
                    onDone(result.message)
                    dismiss()
                } else {
                    error = result.message
                    PaymentHaptics.error()
                }
            }
        }
    }
}

struct PreBookingRedeemSheet: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    let booking: PreBooking
    var onDone: (String) -> Void

    @State private var busy = false
    @State private var error = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("JETZT EINLÖSEN")
                .font(.system(size: 22, weight: .bold, design: .rounded))
                .foregroundStyle(.white)
            Text("\(booking.minutesBooked) Min · bereits bezahlt \(booking.paidPriceMinutes) Min")
                .foregroundStyle(TimepayTheme.textSecondary)
            Text("Geplant: \(booking.plannedStartDate.formatted(date: .abbreviated, time: .shortened))")
                .foregroundStyle(.white)
            Text("Keine Erstattung — Einlösung startet die Freischaltung jetzt.")
                .font(.system(size: 13, weight: .semibold, design: .rounded))
                .foregroundStyle(TimepayTheme.danger)

            if !error.isEmpty {
                Text(error).foregroundStyle(TimepayTheme.danger)
            }

            Spacer()

            Button {
                busy = true
                let result = PreBookingService.redeem(booking, in: modelContext)
                busy = false
                if result.ok {
                    PaymentHaptics.success()
                    onDone(result.message)
                    dismiss()
                } else {
                    error = result.message
                    PaymentHaptics.error()
                }
            } label: {
                Text(busy ? "…" : "Einlösen & freischalten")
                    .font(.system(size: 16, weight: .bold, design: .rounded))
                    .foregroundStyle(.black)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .background(TimepayTheme.accentCyan, in: Capsule())
            }
            .buttonStyle(GlassPrimaryButtonStyle())
            .disabled(busy)

            Button("Abbrechen") { dismiss() }
                .foregroundStyle(TimepayTheme.textSecondary)
                .frame(maxWidth: .infinity)
        }
        .padding(22)
        .background(TimepayTheme.backgroundTop.ignoresSafeArea())
        .preferredColorScheme(.dark)
    }
}
