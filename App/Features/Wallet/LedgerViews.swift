import SwiftUI
import SwiftData

struct LedgerListView: View {
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \LedgerTransaction.createdAt, order: .reverse) private var transactions: [LedgerTransaction]
    @State private var selectedID: UUID?
    @State private var dragOffset: CGFloat = 0
    @State private var atTop = true
    @State private var filter: LedgerFilter = .all
    @State private var searchText = ""

    private var filteredTransactions: [LedgerTransaction] {
        let base = transactions.filter { LedgerLabels.matches(filter, tx: $0) }
        let q = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { return base }
        return base.filter { tx in
            let title = LedgerLabels.title(for: tx)
            let note = tx.note ?? ""
            return title.localizedCaseInsensitiveContains(q)
                || note.localizedCaseInsensitiveContains(q)
        }
    }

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

                filterChips

                HStack(spacing: 10) {
                    Image(systemName: "magnifyingglass")
                        .foregroundStyle(TimepayTheme.textSecondary)
                    TextField("Suche Quest, Gehalt, Garten…", text: $searchText)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .font(.system(size: 14, weight: .medium, design: .rounded))
                        .foregroundStyle(.white)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .background(Color.white.opacity(0.08), in: Capsule())
                .padding(.horizontal, 22)
                .padding(.bottom, 6)

                if transactions.isEmpty {
                    Spacer()
                    Text("Noch keine Buchungen")
                        .font(.system(size: 16, weight: .medium, design: .rounded))
                        .foregroundStyle(TimepayTheme.textSecondary)
                    Spacer()
                } else if filteredTransactions.isEmpty {
                    Spacer()
                    Text("Keine Buchungen für \(filter.label)")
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

                            ForEach(filteredTransactions, id: \.id) { tx in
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
                        DragGesture(minimumDistance: 28)
                            .onChanged { value in
                                // Only pull-down to dismiss — upward scroll must never close the sheet.
                                guard atTop,
                                      value.translation.height > 12,
                                      abs(value.translation.height) > abs(value.translation.width) * 1.2 else {
                                    dragOffset = 0
                                    return
                                }
                                dragOffset = value.translation.height * 0.32
                            }
                            .onEnded { value in
                                let pull = value.translation.height
                                if atTop, pull > 110 {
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

    private var filterChips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(LedgerFilter.allCases) { item in
                    Button {
                        PaymentHaptics.soft()
                        withAnimation(TimepayMotion.snappy) { filter = item }
                    } label: {
                        Text(item.label)
                            .font(.system(size: 13, weight: .semibold, design: .rounded))
                            .foregroundStyle(filter == item ? Color.black : Color.white)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 7)
                            .background {
                                Capsule().fill(
                                    filter == item
                                        ? AnyShapeStyle(TimepayTheme.accentCyan)
                                        : AnyShapeStyle(Color.white.opacity(0.1))
                                )
                            }
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 22)
            .padding(.vertical, 4)
        }
        .fixedSize(horizontal: false, vertical: true)
    }
}

enum LedgerFilter: String, CaseIterable, Identifiable {
    case all, pay, quest, salary, garden, streak, credit, freeze, donate

    var id: String { rawValue }

    var label: String {
        switch self {
        case .all: return "Alle"
        case .pay: return "Zahlung"
        case .quest: return "Quest"
        case .salary: return "Gehalt"
        case .garden: return "Garten"
        case .streak: return "Streak"
        case .credit: return "Kredit"
        case .freeze: return "Freeze"
        case .donate: return "Spende"
        }
    }

    func includes(title: String) -> Bool {
        switch self {
        case .all:
            return true
        case .pay:
            return title == "Zahlung"
        case .quest:
            return title == "Quest"
        case .salary:
            return title == "Gehalt"
        case .garden:
            return title == "Garten"
        case .streak:
            return title == "Streak"
        case .credit:
            return title == "Kredit" || title == "Kreditrückzahlung"
        case .freeze:
            return title == "Freeze Bonus"
        case .donate:
            return title == "Spende"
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

    private var note: String { tx.note ?? "" }

    private var isStorno: Bool {
        note.localizedCaseInsensitiveContains("Storno")
    }

    private var title: String {
        LedgerLabels.title(for: tx)
    }

    private var iconName: String {
        LedgerLabels.icon(for: tx)
    }

    private var accent: Color {
        LedgerLabels.accent(for: tx)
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
        LedgerLabels.title(for: tx)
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

enum LedgerLabels {
    static func matches(_ filter: LedgerFilter, tx: LedgerTransaction) -> Bool {
        filter.includes(title: title(for: tx))
    }

    static func title(for tx: LedgerTransaction) -> String {
        let note = tx.note ?? ""
        if note.localizedCaseInsensitiveContains("Storno") { return "Storno" }
        if note.localizedCaseInsensitiveContains("Kreditrückzahlung") { return "Kreditrückzahlung" }
        if note.localizedCaseInsensitiveContains("Kredit") { return "Kredit" }
        if note.localizedCaseInsensitiveContains("Freeze Bonus") { return "Freeze Bonus" }
        if note.localizedCaseInsensitiveContains("Streak") { return "Streak" }
        if note.localizedCaseInsensitiveContains("Cooling") { return "Cooling" }
        if note.localizedCaseInsensitiveContains("Gehalt") { return "Gehalt" }
        if note.localizedCaseInsensitiveContains("Quest") { return "Quest" }
        if note.localizedCaseInsensitiveContains("PRE-BOOKING") || note.localizedCaseInsensitiveContains("Pre-Booking") {
            return "PRE-BOOKING"
        }
        if note.localizedCaseInsensitiveContains("Autom. Verteilung") {
            return "Autom. Verteilung"
        }
        if note.localizedCaseInsensitiveContains("Sparkonto") {
            return "Sparkonto"
        }
        if note.localizedCaseInsensitiveContains("Spende") || note.localizedCaseInsensitiveContains("Donate") {
            return "Spende"
        }
        if note.localizedCaseInsensitiveContains("Winter") { return "Winter Edition" }
        if note.localizedCaseInsensitiveContains("Karte") || note.localizedCaseInsensitiveContains("Card") {
            return "Karten-Shop"
        }
        if tx.kindValue == .credit { return "Aufstockung" }
        return "Zahlung"
    }

    static func icon(for tx: LedgerTransaction) -> String {
        let note = tx.note ?? ""
        if note.localizedCaseInsensitiveContains("Storno") { return "arrow.uturn.backward.circle.fill" }
        if note.localizedCaseInsensitiveContains("Freeze Bonus") { return "snowflake" }
        if note.localizedCaseInsensitiveContains("Streak") { return "flame.fill" }
        if note.localizedCaseInsensitiveContains("Cooling") { return "hourglass" }
        if note.localizedCaseInsensitiveContains("Gehalt") { return "banknote" }
        if note.localizedCaseInsensitiveContains("Quest") { return "checkmark.circle.fill" }
        if note.localizedCaseInsensitiveContains("Autom. Verteilung") { return "arrow.triangle.branch" }
        if note.localizedCaseInsensitiveContains("Sparkonto") { return "building.columns.fill" }
        if note.localizedCaseInsensitiveContains("Spende") { return "heart.fill" }
        return tx.kindValue == .credit ? "plus.circle.fill" : "wave.3.right"
    }

    static func accent(for tx: LedgerTransaction) -> Color {
        let note = tx.note ?? ""
        if note.localizedCaseInsensitiveContains("Storno") { return TimepayTheme.accentCyan }
        if note.localizedCaseInsensitiveContains("Freeze Bonus") { return TimepayTheme.accentCyan }
        if note.localizedCaseInsensitiveContains("Streak") { return Color.orange }
        if note.localizedCaseInsensitiveContains("Cooling") { return TimepayTheme.accentBlueSoft }
        if note.localizedCaseInsensitiveContains("Gehalt") { return TimepayTheme.success }
        return tx.kindValue == .credit ? TimepayTheme.success : TimepayTheme.accentBlue
    }
}
