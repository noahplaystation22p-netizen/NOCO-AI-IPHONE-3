import SwiftUI

/// Persisted expand/collapse card for Konto sections.
struct CollapsibleSettingsSection<Content: View>: View {
    let title: String
    let subtitle: String
    var icon: String = "folder"
    let storageKey: String
    var defaultExpanded: Bool = false
    @ViewBuilder var content: () -> Content

    @AppStorage private var expanded: Bool

    init(
        title: String,
        subtitle: String,
        icon: String = "folder",
        storageKey: String,
        defaultExpanded: Bool = false,
        @ViewBuilder content: @escaping () -> Content
    ) {
        self.title = title
        self.subtitle = subtitle
        self.icon = icon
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
                    Image(systemName: icon)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(TimepayTheme.accentCyan)
                        .frame(width: 34, height: 34)
                        .background(Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 10, style: .continuous))

                    VStack(alignment: .leading, spacing: 3) {
                        Text(title)
                            .font(.system(size: 15, weight: .bold, design: .rounded))
                            .foregroundStyle(.white)
                        Text(subtitle)
                            .font(.system(size: 12, weight: .medium, design: .rounded))
                            .foregroundStyle(TimepayTheme.textSecondary)
                            .lineLimit(expanded ? 2 : 1)
                    }
                    Spacer(minLength: 8)
                    Image(systemName: expanded ? "chevron.up" : "chevron.down")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(TimepayTheme.textSecondary)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            if expanded {
                VStack(alignment: .leading, spacing: 12) {
                    Rectangle()
                        .fill(Color.white.opacity(0.08))
                        .frame(height: 1)
                        .padding(.vertical, 2)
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
