import SwiftUI
import SwiftData

/// Gehalt vorziehen — Liquidität gegen Flat-Fee; nächster Payday fällt aus.
struct SalaryAdvanceSheet: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    @State private var message = ""
    @State private var success = false
    @State private var busy = false

    private var quote: SalaryAdvanceQuote? {
        SalaryAdvanceService.quote(in: modelContext)
    }

    private var gate: (ok: Bool, message: String) {
        SalaryAdvanceService.availability(in: modelContext)
    }

    var body: some View {
        NavigationStack {
            ZStack {
                LiquidGlassBackground()
                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 18) {
                        hero
                        if let quote {
                            quoteCard(quote)
                        } else {
                            emptyCard
                        }
                        if !message.isEmpty {
                            Text(message)
                                .font(.system(size: 14, weight: .semibold, design: .rounded))
                                .foregroundStyle(success ? TimepayTheme.success : TimepayTheme.danger)
                        }
                    }
                    .padding(20)
                    .padding(.bottom, 28)
                }
            }
            .navigationTitle("Gehalt vorziehen")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Fertig") { dismiss() }
                        .foregroundStyle(TimepayTheme.accentCyan)
                }
            }
        }
        .preferredColorScheme(.dark)
    }

    private var hero: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Dein Gehalt — nur früher")
                .font(.system(size: 24, weight: .bold, design: .rounded))
                .foregroundStyle(.white)
            Text("Du holst das nächste noch offene Gehalt vor. Flat-Gebühr jetzt, an diesem Gehaltstag dann 0 Min. Kein Kredit.")
                .font(.system(size: 14, weight: .medium, design: .rounded))
                .foregroundStyle(TimepayTheme.textSecondary)
        }
    }

    private var emptyCard: some View {
        GlassCard(padding: 18, corner: 20) {
            VStack(alignment: .leading, spacing: 10) {
                Label("Gehalt ist aus", systemImage: "banknote")
                    .font(.system(size: 17, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                Text("Schalte unter Verdienen ein regelmäßiges Gehalt ein — dann kannst du es einmal pro Periode vorziehen.")
                    .font(.system(size: 13, weight: .medium, design: .rounded))
                    .foregroundStyle(TimepayTheme.textSecondary)
            }
        }
    }

    private func quoteCard(_ q: SalaryAdvanceQuote) -> some View {
        GlassCard(padding: 18, corner: 20) {
            VStack(alignment: .leading, spacing: 14) {
                summaryPill(q)
                detailRow("Jetzt aufs Konto", "+\(q.grossMinutes) Min")
                detailRow("Gebühr (\(q.feePercent)%)", "−\(q.feeMinutes) Min")
                detailRow("Netto", "+\(q.netMinutes) Min")
                detailRow("Dieser Payday fällt aus", "0 Min · \(q.nextPaydayLabel)")

                if gate.ok {
                    Text(gate.message)
                        .font(.system(size: 12, weight: .medium, design: .rounded))
                        .foregroundStyle(TimepayTheme.accentCyan)
                } else {
                    Text(gate.message)
                        .font(.system(size: 13, weight: .semibold, design: .rounded))
                        .foregroundStyle(Color.orange)
                }

                Button {
                    take()
                } label: {
                    Text(busy ? "…" : "Jetzt vorziehen")
                        .font(.system(size: 16, weight: .bold, design: .rounded))
                        .foregroundStyle(.black)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(
                            gate.ok ? TimepayTheme.accentCyan : Color.white.opacity(0.2),
                            in: Capsule()
                        )
                }
                .buttonStyle(GlassPrimaryButtonStyle())
                .disabled(!gate.ok || busy)
            }
        }
    }

    private func summaryPill(_ q: SalaryAdvanceQuote) -> some View {
        Text("Du bekommst \(q.grossMinutes) Min jetzt, zahlst \(q.feeMinutes) Min Gebühr, am nächsten Gehaltstag 0 Min.")
            .font(.system(size: 13, weight: .semibold, design: .rounded))
            .foregroundStyle(.white)
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                Capsule(style: .continuous)
                    .fill(TimepayTheme.accentCyan.opacity(0.18))
                    .overlay(Capsule().strokeBorder(TimepayTheme.accentCyan.opacity(0.45), lineWidth: 1))
            )
    }

    private func detailRow(_ title: String, _ value: String) -> some View {
        HStack {
            Text(title)
                .font(.system(size: 14, weight: .medium, design: .rounded))
                .foregroundStyle(TimepayTheme.textSecondary)
            Spacer()
            Text(value)
                .font(.system(size: 14, weight: .bold, design: .rounded))
                .foregroundStyle(.white)
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(
                    Capsule()
                        .fill(TimepayTheme.accentCyan.opacity(0.2))
                        .overlay(Capsule().strokeBorder(TimepayTheme.accentCyan.opacity(0.4), lineWidth: 1))
                )
        }
    }

    private func take() {
        busy = true
        let r = SalaryAdvanceService.takeAdvance(in: modelContext)
        busy = false
        message = r.message
        success = r.ok
        if r.ok {
            PaymentHaptics.success()
        } else {
            PaymentHaptics.warning()
        }
    }
}
