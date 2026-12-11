import SwiftUI

enum TimepayTab: Hashable, CaseIterable {
    case home
    case wallet
    case nfc
    case activities
    case more

    var title: String {
        switch self {
        case .home: return "Home"
        case .wallet: return "Wallet"
        case .nfc: return "NFC"
        case .activities: return "Aktivität"
        case .more: return "Mehr"
        }
    }

    var systemImage: String {
        switch self {
        case .home: return "house.fill"
        case .wallet: return "creditcard.fill"
        case .nfc: return "wave.3.right"
        case .activities: return "checkmark.circle.fill"
        case .more: return "gearshape.fill"
        }
    }
}

struct LiquidGlassTabBar: View {
    @Binding var selection: TimepayTab
    @Namespace private var bubbleNS

    var body: some View {
        HStack(spacing: 2) {
            ForEach(TimepayTab.allCases, id: \.self) { tab in
                tabButton(tab)
            }
        }
        .padding(8)
        .background {
            ZStack {
                Capsule(style: .continuous)
                    .fill(.ultraThinMaterial)

                Capsule(style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [
                                Color.white.opacity(0.16),
                                Color.white.opacity(0.04),
                                TimepayTheme.accentBlue.opacity(0.12)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )

                Capsule(style: .continuous)
                    .strokeBorder(TimepayTheme.glassStrokeGradient, lineWidth: 1.15)

                // Top specular
                Capsule(style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [Color.white.opacity(0.28), .clear],
                            startPoint: .top,
                            endPoint: .center
                        )
                    )
                    .padding(1)
                    .blendMode(.plusLighter)
                    .opacity(0.5)
            }
            .shadow(color: .black.opacity(0.45), radius: 28, y: 14)
            .shadow(color: TimepayTheme.accentBlue.opacity(0.35), radius: 22, y: 6)
        }
        .padding(.horizontal, 16)
        .padding(.bottom, 8)
    }

    private func tabButton(_ tab: TimepayTab) -> some View {
        let selected = selection == tab
        return Button {
            withAnimation(.spring(response: 0.42, dampingFraction: 0.72)) {
                selection = tab
            }
        } label: {
            VStack(spacing: 5) {
                ZStack {
                    if selected {
                        Capsule(style: .continuous)
                            .fill(TimepayTheme.accentGradient)
                            .matchedGeometryEffect(id: "bubble", in: bubbleNS)
                            .frame(width: 54, height: 38)
                            .overlay {
                                Capsule(style: .continuous)
                                    .strokeBorder(Color.white.opacity(0.35), lineWidth: 0.8)
                            }
                            .shadow(color: TimepayTheme.accentBlue.opacity(0.65), radius: 12, y: 3)
                            .shadow(color: TimepayTheme.accentCyan.opacity(0.35), radius: 8, y: 0)
                    }

                    Image(systemName: tab.systemImage)
                        .font(.system(size: selected ? 17 : 15, weight: .semibold))
                        .foregroundStyle(selected ? Color.white : TimepayTheme.textSecondary)
                        .scaleEffect(selected ? 1.05 : 1.0)
                }
                .frame(height: 38)

                Text(tab.title)
                    .font(.system(size: 10, weight: selected ? .bold : .medium, design: .rounded))
                    .foregroundStyle(selected ? TimepayTheme.accentCyan : TimepayTheme.textSecondary)
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(tab.title)
    }
}
