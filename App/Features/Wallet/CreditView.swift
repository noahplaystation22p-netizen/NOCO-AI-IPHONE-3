import SwiftUI
import SwiftData

/// Konto → Kredit: borrow minutes when liquid is low, choose term, repay with interest + overdue rules.
struct CreditView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var principal = 10
    @State private var termDays = 1
    @State private var assessment = CreditService.Assessment(
        score: 0, tier: .ineligible, savings: 0, balance: 0, lowBalanceDaysApprox: 0, explanation: []
    )
    @State private var quote: CreditService.Quote?
    @State private var message = ""
    @State private var successFlash = false
    @State private var ringSpin = false
    @State private var gauge: CGFloat = 0
    @State private var step = 0
    @AppStorage("timepay.credit.introSeen") private var creditIntroSeen = false
    @State private var showIntro = false

    var body: some View {
        NavigationStack {
            ZStack {
                LiquidGlassBackground()
                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 18) {
                        hero
                        if CreditService.debtStatus(in: modelContext) != nil {
                            debtCard
                        } else {
                            scoreCard
                            if assessment.eligible {
                                borrowCard
                            }
                            explainCard
                        }
                        if !message.isEmpty {
                            Text(message)
                                .font(.system(size: 14, weight: .semibold, design: .rounded))
                                .foregroundStyle(successFlash ? TimepayTheme.success : TimepayTheme.danger)
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.bottom, 40)
                }
            }
            .navigationTitle("Kredit")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Fertig") { dismiss() }
                        .foregroundStyle(TimepayTheme.accentCyan)
                }
            }
            .preferredColorScheme(.dark)
            .onAppear {
                refresh(animated: true)
                _ = CreditService.processDailyState(in: modelContext)
                CreditService.rescheduleCreditIfNeeded(in: modelContext)
                if !creditIntroSeen, CreditService.debtStatus(in: modelContext) == nil {
                    showIntro = true
                }
            }
            .sheet(isPresented: $showIntro) {
                CreditZeroIntroSheet {
                    creditIntroSeen = true
                    showIntro = false
                }
                .presentationDetents([.large])
            }
        }
    }

    private var hero: some View {
        VStack(spacing: 14) {
            ZStack {
                Circle()
                    .strokeBorder(
                        AngularGradient(
                            colors: [
                                TimepayTheme.accentCyan,
                                TimepayTheme.accentBlue,
                                Color.orange.opacity(0.7),
                                TimepayTheme.accentCyan
                            ],
                            center: .center
                        ),
                        lineWidth: 3
                    )
                    .frame(width: 120, height: 120)
                    .rotationEffect(.degrees(ringSpin ? 360 : 0))
                    .opacity(0.85)

                Circle()
                    .trim(from: 0, to: gauge)
                    .stroke(TimepayTheme.accentCyan, style: StrokeStyle(lineWidth: 8, lineCap: .round))
                    .frame(width: 96, height: 96)
                    .rotationEffect(.degrees(-90))

                VStack(spacing: 4) {
                    MorphingSymbol(
                        systemName: successFlash ? "checkmark" : "banknote.fill",
                        size: 26,
                        tint: successFlash ? TimepayTheme.success : TimepayTheme.accentCyan
                    )
                    Text("\(assessment.score)")
                        .font(.system(size: 26, weight: .heavy, design: .rounded).monospacedDigit())
                        .foregroundStyle(.white)
                        .contentTransition(.numericText())
                        .padding(.horizontal, 12)
                        .padding(.vertical, 4)
                        .background(
                            Capsule(style: .continuous)
                                .fill(Color.black.opacity(0.45))
                                .overlay(
                                    Capsule(style: .continuous)
                                        .strokeBorder(TimepayTheme.accentCyan.opacity(0.45), lineWidth: 1)
                                )
                        )
                }
            }
            .frame(height: 140)

            Text(assessment.tier.title)
                .font(.system(size: 20, weight: .bold, design: .rounded))
                .foregroundStyle(.white)
            Text(assessment.tier.accentHint)
                .font(.system(size: 13, weight: .medium, design: .rounded))
                .foregroundStyle(TimepayTheme.textSecondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 8)
    }

    private var scoreCard: some View {
        GlassCard(padding: 16, corner: 22) {
            VStack(alignment: .leading, spacing: 10) {
                Text("BONITÄT")
                    .font(.system(size: 11, weight: .bold, design: .rounded))
                    .tracking(1.1)
                    .foregroundStyle(TimepayTheme.textSecondary)
                HStack {
                    Label("\(assessment.balance) Min Konto", systemImage: "creditcard")
                    Spacer()
                    Label("\(assessment.savings) Min Spar", systemImage: "lock.rectangle.stack")
                }
                .font(.system(size: 13, weight: .semibold, design: .rounded))
                .foregroundStyle(.white.opacity(0.9))

                if assessment.eligible {
                    Text("Ab \(assessment.tier.interestPercent) % Zins (1 Tag) — längere Frist = Aufschlag")
                        .font(.system(size: 14, weight: .bold, design: .rounded))
                        .foregroundStyle(TimepayTheme.accentCyan)
                } else {
                    Text("Erst offenen Kredit tilgen")
                        .font(.system(size: 14, weight: .bold, design: .rounded))
                        .foregroundStyle(TimepayTheme.danger)
                }
            }
        }
    }

    private var borrowCard: some View {
        GlassCard(padding: 16, corner: 22) {
            VStack(alignment: .leading, spacing: 14) {
                Text("Kredit nehmen")
                    .font(.system(size: 16, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)

                TimeWheels.IntWheel(
                    title: "Betrag",
                    value: $principal,
                    range: 5...60,
                    unit: "Min",
                    step: 5
                )
                .onChange(of: principal) { _, _ in
                    updateQuote()
                }

                VStack(alignment: .leading, spacing: 8) {
                    Text("Rückzahlung bis")
                        .font(.system(size: 12, weight: .bold, design: .rounded))
                        .foregroundStyle(TimepayTheme.textSecondary)
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(CreditService.offeredTermDays, id: \.self) { days in
                                termChip(days)
                            }
                        }
                    }
                    Text("Du entscheidest, wann fällig — je später, desto höher der effektive Zins (Bonität).")
                        .font(.footnote)
                        .foregroundStyle(TimepayTheme.textSecondary)
                }

                if let quote {
                    VStack(alignment: .leading, spacing: 8) {
                        row("Heute erhalten", "+\(quote.principal) Min")
                        row("Zurückzahlen", "\(quote.repay) Min")
                        row("Zinsen", "\(quote.interest) Min (~\(quote.effectiveInterestPercent) %)")
                        row("Fällig am", quote.dueAt.formatted(date: .abbreviated, time: .omitted))
                    }
                    .padding(.top, 4)

                    Text("Tilgung jederzeit möglich. Eingehende Minuten (Gehalt, Quests, …) gehen zuerst an den Kredit. Nach Fälligkeit steigt die Schuld jeden Tag. Nach \(CreditService.enforcementGraceDays) Tagen überfällig: tägliche Abbuchung, es bleiben \(CreditService.enforcementWalletFloor) Min.")
                        .font(.system(size: 12, weight: .medium, design: .rounded))
                        .foregroundStyle(TimepayTheme.textSecondary)
                }

                Button {
                    take()
                } label: {
                    Text(quote.map { "\($0.principal) Min für \(termDays) Tag(e)" } ?? "Kredit nehmen")
                        .font(.system(size: 17, weight: .bold, design: .rounded))
                        .foregroundStyle(.black)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 15)
                        .background(TimepayTheme.accentCyan, in: Capsule())
                }
                .buttonStyle(GlassPrimaryButtonStyle())
                .disabled(quote == nil)
            }
        }
    }

    private func termChip(_ days: Int) -> some View {
        Button {
            termDays = days
            updateQuote()
            PaymentHaptics.soft()
        } label: {
            VStack(spacing: 2) {
                Text("\(days)")
                    .font(.system(size: 17, weight: .bold, design: .rounded))
                Text(days == 1 ? "Tag" : "Tage")
                    .font(.system(size: 10, weight: .semibold, design: .rounded))
            }
            .foregroundStyle(termDays == days ? .black : .white)
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(termDays == days ? TimepayTheme.accentCyan : Color.white.opacity(0.1), in: Capsule())
        }
        .buttonStyle(.plain)
    }

    private var explainCard: some View {
        GlassCard(padding: 16, corner: 22) {
            VStack(alignment: .leading, spacing: 10) {
                Text("SO WIRD GEWERTET")
                    .font(.system(size: 11, weight: .bold, design: .rounded))
                    .tracking(1.1)
                    .foregroundStyle(TimepayTheme.textSecondary)
                ForEach(Array(assessment.explanation.enumerated()), id: \.offset) { _, line in
                    HStack(alignment: .top, spacing: 8) {
                        Image(systemName: "circle.fill")
                            .font(.system(size: 5))
                            .foregroundStyle(TimepayTheme.accentCyan)
                            .padding(.top, 6)
                        Text(line)
                            .font(.system(size: 13, weight: .medium, design: .rounded))
                            .foregroundStyle(.white.opacity(0.9))
                    }
                }
                Text("Mindestens doppelte Rückzahlung bei 1 Tag — schlechtere Bonität und längere Laufzeit erhöhen den Prozentsatz.")
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                    .foregroundStyle(TimepayTheme.accentCyan)
                    .padding(.top, 4)
            }
        }
    }

    private var debtCard: some View {
        let status = CreditService.debtStatus(in: modelContext)
        let timeline = CreditService.timeline(in: modelContext)
        return GlassCard(padding: 16, corner: 22) {
            VStack(alignment: .leading, spacing: 12) {
                Label("Offener Kredit", systemImage: "exclamationmark.triangle.fill")
                    .font(.system(size: 16, weight: .bold, design: .rounded))
                    .foregroundStyle(Color.orange)

                if let status {
                    row("Noch offen", "\(status.repay) Min")
                    if status.repay > status.baseRepay {
                        row("Ursprünglich vereinbart", "\(status.baseRepay) Min")
                    }
                    row("Aufgenommen", "\(status.principal) Min")
                    row(
                        status.daysOverdue > 0 ? "Überfällig seit" : "Fällig am",
                        status.due.formatted(date: .abbreviated, time: .omitted)
                    )
                    if status.daysOverdue > 0 {
                        Text("+\(status.daysOverdue) Tag(e) überfällig — Schuld steigt täglich.")
                            .font(.system(size: 12, weight: .semibold, design: .rounded))
                            .foregroundStyle(TimepayTheme.danger)
                    }
                    if status.enforcementActive {
                        Text("Zwangsvollstreckung aktiv: täglich Abbuchung, mindestens \(CreditService.enforcementWalletFloor) Min bleiben.")
                            .font(.system(size: 12, weight: .bold, design: .rounded))
                            .foregroundStyle(Color.orange)
                    }
                }

                VStack(alignment: .leading, spacing: 10) {
                    Text("TIMELINE")
                        .font(.system(size: 11, weight: .bold, design: .rounded))
                        .tracking(1.1)
                        .foregroundStyle(TimepayTheme.textSecondary)
                    ForEach(timeline) { step in
                        timelineRow(step)
                    }
                }
                .padding(.top, 4)

                Button {
                    let n = CreditService.collectAvailable(in: modelContext)
                    PaymentHaptics.medium()
                    message = n > 0 ? "\(n) Min zurückgezahlt" : "Kein Guthaben zum Tilgen"
                    successFlash = n > 0
                    refresh(animated: false)
                } label: {
                    Text("Jetzt tilgen soweit möglich")
                        .font(.system(size: 16, weight: .bold, design: .rounded))
                        .foregroundStyle(.black)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(TimepayTheme.accentCyan, in: Capsule())
                }
                .buttonStyle(GlassPrimaryButtonStyle())
            }
        }
    }

    private func timelineRow(_ step: CreditService.TimelineStep) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Circle()
                .fill(step.completed ? TimepayTheme.success : (step.warning ? Color.orange : Color.white.opacity(0.2)))
                .frame(width: 10, height: 10)
                .padding(.top, 4)
            VStack(alignment: .leading, spacing: 2) {
                Text(step.title)
                    .font(.system(size: 14, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                Text(step.subtitle)
                    .font(.system(size: 12, weight: .medium, design: .rounded))
                    .foregroundStyle(TimepayTheme.textSecondary)
                if let date = step.date {
                    Text(date.formatted(date: .abbreviated, time: .omitted))
                        .font(.system(size: 11, weight: .medium, design: .rounded))
                        .foregroundStyle(TimepayTheme.textSecondary.opacity(0.8))
                }
            }
            Spacer()
        }
    }

    private func row(_ title: String, _ value: String) -> some View {
        HStack {
            Text(title)
                .font(.system(size: 13, weight: .medium, design: .rounded))
                .foregroundStyle(TimepayTheme.textSecondary)
            Spacer()
            Text(value)
                .font(.system(size: 14, weight: .bold, design: .rounded))
                .foregroundStyle(.white)
        }
    }

    private func refresh(animated: Bool) {
        assessment = CreditService.assessment(in: modelContext)
        updateQuote()
        let target = CGFloat(assessment.score) / 100
        if animated, !reduceMotion {
            withAnimation(.linear(duration: 10).repeatForever(autoreverses: false)) { ringSpin = true }
            withAnimation(TimepayMotion.bloom) { gauge = target }
        } else {
            gauge = target
        }
    }

    private func updateQuote() {
        quote = assessment.eligible
            ? CreditService.quote(principal: principal, termDays: termDays, in: modelContext)
            : nil
    }

    private func take() {
        PaymentHaptics.confirmTap()
        let result = CreditService.takeCredit(principal: principal, termDays: termDays, in: modelContext)
        message = result.message
        successFlash = result.success
        if result.success {
            PaymentHaptics.successCascade()
            withAnimation(TimepayMotion.hero) { step += 1 }
        } else {
            PaymentHaptics.error()
        }
        refresh(animated: true)
    }
}

// MARK: - Empty intro (no open debt)

private struct CreditZeroIntroSheet: View {
    var onContinue: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var glow = false

    var body: some View {
        ZStack {
            LiquidGlassBackground()
            VStack(spacing: 22) {
                Spacer(minLength: 12)
                ZStack {
                    Circle()
                        .fill(
                            RadialGradient(
                                colors: [TimepayTheme.accentCyan.opacity(0.35), Color.clear],
                                center: .center,
                                startRadius: 10,
                                endRadius: 120
                            )
                        )
                        .frame(width: 220, height: 220)
                    Image(systemName: "banknote.fill")
                        .font(.system(size: 84, weight: .bold))
                        .foregroundStyle(TimepayTheme.accentCyan)
                        .symbolEffect(.pulse, options: .repeating.speed(0.35), isActive: !reduceMotion && glow)
                        .scaleEffect(glow ? 1 : 0.75)
                }
                .frame(height: 200)

                Text("Kredit — wenn Liquidität eng wird")
                    .font(.system(size: 26, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                    .multilineTextAlignment(.center)
                Text("Fremdes Geld mit Laufzeit und Zins. Bonität entscheidet. Für nur früher Gehalt nutze „Gehalt vorziehen“ — das ist kein Kredit.")
                    .font(.system(size: 15, weight: .medium, design: .rounded))
                    .foregroundStyle(TimepayTheme.textSecondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 8)

                Text("Zum Schließen nach unten ziehen")
                    .font(.system(size: 13, weight: .semibold, design: .rounded))
                    .foregroundStyle(TimepayTheme.accentCyan)

                Spacer()
                Button {
                    PaymentHaptics.soft()
                    onContinue()
                } label: {
                    Text("Bonität ansehen")
                        .font(.system(size: 16, weight: .bold, design: .rounded))
                        .foregroundStyle(.black)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(TimepayTheme.accentCyan, in: Capsule())
                }
                .buttonStyle(GlassPrimaryButtonStyle())
                .padding(.horizontal, 8)
                .padding(.bottom, 12)
            }
            .padding(22)
        }
        .preferredColorScheme(.dark)
        .onAppear {
            withAnimation(TimepayMotion.bloom) { glow = true }
        }
    }
}