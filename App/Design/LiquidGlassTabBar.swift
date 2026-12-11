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

    var body: some View {
        HStack(spacing: 4) {
            ForEach(TimepayTab.allCases, id: \.self) { tab in
                tabButton(tab)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 10)
        .background {
            Capsule(style: .continuous)
                .fill(.ultraThinMaterial)
                .overlay {
                    Capsule(style: .continuous)
                        .strokeBorder(
                            LinearGradient(
                                colors: [
                                    Color.white.opacity(0.45),
                                    Color.white.opacity(0.12),
                                    TimepayTheme.accentBlue.opacity(0.35)
                                ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            lineWidth: 1.1
                        )
                }
                .shadow(color: Color.black.opacity(0.35), radius: 24, y: 10)
                .shadow(color: TimepayTheme.accentBlue.opacity(0.25), radius: 18, y: 4)
        }
        .padding(.horizontal, 18)
        .padding(.bottom, 10)
    }

    private func tabButton(_ tab: TimepayTab) -> some View {
        let selected = selection == tab
        return Button {
            withAnimation(.spring(response: 0.38, dampingFraction: 0.78)) {
                selection = tab
            }
        } label: {
            VStack(spacing: 4) {
                ZStack {
                    if selected {
                        Capsule(style: .continuous)
                            .fill(TimepayTheme.accentGradient)
                            .frame(width: 52, height: 36)
                            .shadow(color: TimepayTheme.accentBlue.opacity(0.55), radius: 10, y: 2)
                    }
                    Image(systemName: tab.systemImage)
                        .font(.system(size: selected ? 17 : 16, weight: .semibold))
                        .foregroundStyle(selected ? Color.white : TimepayTheme.textSecondary)
                }
                .frame(height: 36)

                Text(tab.title)
                    .font(.system(size: 10, weight: selected ? .semibold : .medium, design: .rounded))
                    .foregroundStyle(selected ? TimepayTheme.accentBlueSoft : TimepayTheme.textSecondary)
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(tab.title)
    }
}
