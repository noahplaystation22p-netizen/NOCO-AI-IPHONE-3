import SwiftUI
import SwiftData

/// Konto → Kredit: borrow minutes when liquid is low, repay ≥2× based on creditworthiness.
struct CreditView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var principal = 10
    @State private var assessment = CreditService.Assessment(
        score: 0, tier: .ineligible, savings: 0, balance: 0, lowBalanceDaysApprox: 0, explanation: []
    )
    @State private var quote: CreditService.Quote?
    @State private var message = ""
    @State private var successFlash = false
    @State private var ringSpin = false
    @State private var gauge: CGFloat = 0
    @State private var step = 0

    var body: some View {
        NavigationStack {
            ZStack {
                LiquidGlassBackground()
                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 18) {
                        hero
                        if let debt = CreditService.openDebt(in: modelContext) {
                            debtCard(debt)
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
                CreditService.rescheduleCreditIfNeeded(in: modelContext)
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

                VStack(spacing: 2) {
                    MorphingSymbol(
                        systemName: successFlash ? "checkmark" : "banknote.fill",
                        size: 28,
                        tint: successFlash ? TimepayTheme.success : .white
                    )
                    Text("\(assessment.score)")
                        .font(.system(size: 22, weight: .bold, design: .rounded).monospacedDigit())
                        .foregroundStyle(.white)
                        .contentTransition(.numericText())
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
                    Text("Zins ab \(assessment.tier.interestPercent) % · mind. 100 %")
                        .font(.system(size: 14, weight: .bold, design: .rounded))
                        .foregroundStyle(TimepayTheme.accentCyan)
                } else {
                    Text("Kein Kredit möglich")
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
                    quote = CreditService.quote(principal: principal, in: modelContext)
                }

                if let quote {
                    VStack(alignment: .leading, spacing: 8) {
                        row("Heute erhalten", "+\(quote.principal) Min")
                        row("Zurückzahlen", "\(quote.repay) Min")
                        row("Zinsen", "\(quote.interest) Min (\(quote.tier.interestPercent) %)")
                        row("Fällig", quote.dueAt.formatted(date: .abbreviated, time: .omitted))
                    }
                    .padding(.top, 4)

                    Text("Rückzahlung wird automatisch von eingehenden Minuten (Gehalt, Quests, …) abgezogen — mindestens das Doppelte.")
                        .font(.system(size: 12, weight: .medium, design: .rounded))
                        .foregroundStyle(TimepayTheme.textSecondary)
                }

                Button {
                    take()
                } label: {
                    Text(quote.map { "\($0.principal) Min Kredit nehmen" } ?? "Kredit nehmen")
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
                Text("Immer mindestens 100 % Zinsen (2× zurück). Schlechtere Bonität = höherer Aufschlag.")
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                    .foregroundStyle(TimepayTheme.accentCyan)
                    .padding(.top, 4)
            }
        }
    }

    private func debtCard(_ debt: (principal: Int, repay: Int, due: Date)) -> some View {
        GlassCard(padding: 16, corner: 22) {
            VStack(alignment: .leading, spacing: 10) {
                Label("Offener Kredit", systemImage: "exclamationmark.triangle.fill")
                    .font(.system(size: 16, weight: .bold, design: .rounded))
                    .foregroundStyle(Color.orange)
                row("Noch offen", "\(debt.repay) Min")
                row("Ursprünglich", "\(debt.principal) Min")
                row("Fällig seit/am", debt.due.formatted(date: .abbreviated, time: .omitted))
                Text("Eingehende Minuten werden zuerst zur Rückzahlung genutzt.")
                    .font(.system(size: 12, weight: .medium, design: .rounded))
                    .foregroundStyle(TimepayTheme.textSecondary)
                Button {
                    let n = CreditService.collectAvailable(in: modelContext)
                    PaymentHaptics.medium()
                    message = n > 0 ? "\(n) Min zurückgezahlt" : "Kein Guthaben zum Tilgen"
                    successFlash = n > 0
                    refresh(animated: true)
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
        quote = assessment.eligible ? CreditService.quote(principal: principal, in: modelContext) : nil
        let target = CGFloat(assessment.score) / 100
        if animated, !reduceMotion {
            withAnimation(.linear(duration: 10).repeatForever(autoreverses: false)) { ringSpin = true }
            withAnimation(TimepayMotion.bloom) { gauge = target }
        } else {
            gauge = target
        }
    }

    private func take() {
        PaymentHaptics.confirmTap()
        let result = CreditService.takeCredit(principal: principal, in: modelContext)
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
