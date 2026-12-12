import SwiftUI

/// Persisted expand/collapse card for Konto sections.
struct CollapsibleSettingsSection<Content: View>: View {
    let title: String
    let subtitle: String
    let storageKey: String
    var defaultExpanded: Bool = false
    @ViewBuilder var content: () -> Content

    @AppStorage private var expanded: Bool

    init(
        title: String,
        subtitle: String,
        storageKey: String,
        defaultExpanded: Bool = false,
        @ViewBuilder content: @escaping () -> Content
    ) {
        self.title = title
        self.subtitle = subtitle
        self.storageKey = storageKey
        self.defaultExpanded = defaultExpanded
        self.content = content
        _expanded = AppStorage(wrappedValue: defaultExpanded, storageKey)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button {
                withAnimation(TimepayMotion.snappy) { expanded.toggle() }
                PaymentHaptics.soft()
            } label: {
                HStack(alignment: .center, spacing: 12) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(title)
                            .font(.system(size: 13, weight: .bold, design: .rounded))
                            .tracking(0.6)
                            .foregroundStyle(TimepayTheme.textSecondary)
                        if !expanded {
                            Text(subtitle)
                                .font(.system(size: 12, weight: .medium, design: .rounded))
                                .foregroundStyle(TimepayTheme.textSecondary.opacity(0.85))
                                .lineLimit(1)
                        }
                    }
                    Spacer()
                    Image(systemName: expanded ? "chevron.up" : "chevron.down")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(TimepayTheme.textSecondary)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            if expanded {
                VStack(alignment: .leading, spacing: 12) {
                    content()
                }
                .padding(.top, 12)
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .modifier(LiquidGlassPanel(corner: 22))
    }
}
