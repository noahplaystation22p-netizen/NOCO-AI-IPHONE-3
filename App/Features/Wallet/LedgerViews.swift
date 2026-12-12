import SwiftUI
import SwiftData

struct LedgerListView: View {
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \LedgerTransaction.createdAt, order: .reverse) private var transactions: [LedgerTransaction]
    @State private var selectedID: UUID?
    @State private var dragOffset: CGFloat = 0
    @State private var atTop = true

    private var selectedTx: LedgerTransaction? {
        guard let selectedID else { return nil }
        return transactions.first { $0.id == selectedID }
    }

    var body: some View {
        ZStack {
            LiquidGlassBackground()
            VStack(spacing: 0) {
                Capsule()
                    .fill(Color.white.opacity(0.28))
                    .frame(width: 40, height: 5)
                    .padding(.top, 10)

                HStack {
                    Text("Kontoauszug")
                        .font(.system(size: 28, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                    Spacer()
                    Button {
                        PaymentHaptics.soft()
                        dismiss()
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(.white.opacity(0.85))
                            .frame(width: 36, height: 36)
                            .background(.ultraThinMaterial, in: Circle())
                            .overlay(Circle().strokeBorder(Color.white.opacity(0.18), lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 22)
                .padding(.top, 12)
                .padding(.bottom, 8)

                if transactions.isEmpty {
                    Spacer()
                    Text("Noch keine Buchungen")
                        .font(.system(size: 16, weight: .medium, design: .rounded))
                        .foregroundStyle(TimepayTheme.textSecondary)
                    Spacer()
                } else {
                    ScrollView(showsIndicators: false) {
                        LazyVStack(spacing: 10) {
                            GeometryReader { geo in
                                Color.clear.preference(
                                    key: LedgerScrollOffsetKey.self,
                                    value: geo.frame(in: .named("ledgerScroll")).minY
                                )
                            }
                            .frame(height: 0)

                            ForEach(transactions, id: \.id) { tx in
                                Button {
                                    PaymentHaptics.light()
                                    selectedID = tx.id
                                } label: {
                                    LedgerRow(tx: tx)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.horizontal, 22)
                        .padding(.top, 8)
                        .padding(.bottom, 36)
                    }
                    .coordinateSpace(name: "ledgerScroll")
                    .onPreferenceChange(LedgerScrollOffsetKey.self) { minY in
                        atTop = minY >= -2
                    }
                    .simultaneousGesture(
                        DragGesture(minimumDistance: 20)
                            .onChanged { value in
                                guard atTop, value.translation.height > 0 else {
                                    dragOffset = 0
                                    return
                                }
                                dragOffset = value.translation.height * 0.35
                            }
                            .onEnded { value in
                                if atTop, value.translation.height > 110 {
                                    PaymentHaptics.soft()
                                    dismiss()
                                }
                                withAnimation(.spring(response: 0.35, dampingFraction: 0.86)) {
                                    dragOffset = 0
                                }
                            }
                    )
                }
            }
            .offset(y: max(0, dragOffset))
        }
        .sheet(isPresented: Binding(
            get: { selectedID != nil },
            set: { if !$0 { selectedID = nil } }
        )) {
            if let tx = selectedTx {
                LedgerDetailView(tx: tx)
                    .presentationDetents([.medium, .large])
                    .presentationDragIndicator(.visible)
                    .presentationCornerRadius(28)
            }
        }
    }
}

private struct LedgerScrollOffsetKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = nextValue()
    }
}

struct LedgerRow: View {
    let tx: LedgerTransaction

    var body: some View {
        HStack(spacing: 14) {
            ZStack {
                Circle()
                    .fill(.ultraThinMaterial)
                    .frame(width: 42, height: 42)
                Image(systemName: iconName)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(accent)
            }

            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.system(size: 15, weight: .semibold, design: .rounded))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                Text(tx.createdAt.formatted(date: .abbreviated, time: .shortened))
                    .font(.system(size: 12, weight: .medium, design: .rounded))
                    .foregroundStyle(TimepayTheme.textSecondary)
            }

            Spacer()

            Text(amountText)
                .font(.system(size: 17, weight: .bold, design: .rounded).monospacedDigit())
                .foregroundStyle(tx.kindValue == .credit ? TimepayTheme.success : .white)
                .contentTransition(.numericText())
        }
        .padding(14)
        .background {
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(.ultraThinMaterial)
                .overlay {
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .fill(Color.white.opacity(0.04))
                }
                .overlay {
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .strokeBorder(TimepayTheme.glassStrokeGradient, lineWidth: 1)
                }
        }
    }

    private var isStorno: Bool {
        (tx.note ?? "").localizedCaseInsensitiveContains("Storno")
    }

    private var title: String {
        if isStorno { return "Storno" }
        if tx.kindValue == .credit { return "Aufstockung" }
        return "Zahlung"
    }

    private var iconName: String {
        if isStorno { return "arrow.uturn.backward.circle.fill" }
        return tx.kindValue == .credit ? "plus.circle.fill" : "wave.3.right"
    }

    private var accent: Color {
        if isStorno { return TimepayTheme.accentCyan }
        return tx.kindValue == .credit ? TimepayTheme.success : TimepayTheme.accentBlue
    }

    private var amountText: String {
        "\(tx.kindValue == .credit ? "+" : "-")\(tx.amountMinutes)"
    }
}

struct LedgerDetailView: View {
    let tx: LedgerTransaction
    @Environment(\.dismiss) private var dismiss

    private var isStorno: Bool {
        (tx.note ?? "").localizedCaseInsensitiveContains("Storno")
    }

    private var artLabel: String {
        if isStorno { return "Storno" }
        return tx.kindValue == .credit ? "Aufstockung" : "Zahlung"
    }

    var body: some View {
        ZStack {
            LiquidGlassBackground()
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 18) {
                    HStack {
                        Text("Buchung")
                            .font(.system(size: 24, weight: .bold, design: .rounded))
                            .foregroundStyle(.white)
                        Spacer()
                        Button {
                            dismiss()
                        } label: {
                            Image(systemName: "xmark")
                                .font(.system(size: 13, weight: .bold))
                                .foregroundStyle(.white.opacity(0.85))
                                .frame(width: 32, height: 32)
                                .background(.ultraThinMaterial, in: Circle())
                        }
                        .buttonStyle(.plain)
                    }

                    GlassCard(padding: 20, corner: 24) {
                        VStack(spacing: 10) {
                            Text(artLabel)
                                .font(.system(size: 14, weight: .semibold, design: .rounded))
                                .foregroundStyle(TimepayTheme.textSecondary)
                            Text("\(tx.kindValue == .credit ? "+" : "−")\(tx.amountMinutes) Min")
                                .font(.system(size: 44, weight: .bold, design: .rounded))
                                .foregroundStyle(tx.kindValue == .credit ? TimepayTheme.success : .white)
                                .contentTransition(.numericText())
                        }
                        .frame(maxWidth: .infinity)
                    }

                    GlassCard(padding: 16, corner: 20) {
                        VStack(spacing: 14) {
                            detailRow("Art", artLabel)
                            detailRow("Status", statusLabel)
                            detailRow("Datum", tx.createdAt.formatted(date: .long, time: .shortened))
                            detailRow("Quelle", sourceLabel)
                            if let note = tx.note, !note.isEmpty {
                                detailRow("Notiz", note)
                            }
                            if let tag = tx.tagId, !tag.isEmpty {
                                detailRow("Tag-ID", tag)
                            }
                            if let req = tx.requestId, !req.isEmpty {
                                detailRow("Request", String(req.prefix(12)) + "…")
                            }
                        }
                    }
                }
                .padding(22)
            }
        }
    }

    private var statusLabel: String {
        switch tx.statusValue {
        case .posted: return "Gebucht"
        case .pending: return "Ausstehend"
        case .failed: return "Fehlgeschlagen"
        }
    }

    private var sourceLabel: String {
        switch PaymentSource(rawValue: tx.source) ?? .manual {
        case .coreNFC: return "NFC"
        case .appIntent: return "App Intent / Pay"
        case .urlScheme: return "URL-Schema"
        case .manual: return isStorno ? "Storno (App)" : "Manuell"
        }
    }

    private func detailRow(_ title: String, _ value: String) -> some View {
        HStack(alignment: .top) {
            Text(title)
                .font(.system(size: 13, weight: .medium, design: .rounded))
                .foregroundStyle(TimepayTheme.textSecondary)
            Spacer()
            Text(value)
                .font(.system(size: 14, weight: .semibold, design: .rounded))
                .foregroundStyle(.white)
                .multilineTextAlignment(.trailing)
        }
    }
}
