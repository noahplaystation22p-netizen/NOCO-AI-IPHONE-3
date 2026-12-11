import SwiftUI

enum DockTab: Hashable {
    case home
    case pay
    case account
}

/// Floating liquid-glass dock inspired by the provided screenshots:
/// Home | Pay (center) | Konto  +  separate NFC bubble.
struct GlassDock: View {
    @Binding var tab: DockTab
    var onNFC: () -> Void

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            HStack(spacing: 0) {
                dockItem(.home, title: "Home", icon: "house")
                dockItem(.pay, title: "Zahlen", icon: "arrow.up.arrow.down")
                dockItem(.account, title: "Konto", icon: "person")
            }
            .padding(6)
            .background {
                Capsule(style: .continuous)
                    .fill(.ultraThinMaterial)
                    .overlay {
                        Capsule(style: .continuous)
                            .fill(Color.white.opacity(0.06))
                    }
                    .overlay {
                        Capsule(style: .continuous)
                            .strokeBorder(
                                LinearGradient(
                                    colors: [Color.white.opacity(0.35), Color.white.opacity(0.08)],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                ),
                                lineWidth: 1
                            )
                    }
                    .shadow(color: .black.opacity(0.45), radius: 20, y: 10)
            }

            Button(action: onNFC) {
                Image(systemName: "wave.3.right")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 56, height: 56)
                    .background {
                        Circle()
                            .fill(.ultraThinMaterial)
                            .overlay { Circle().fill(Color.white.opacity(0.08)) }
                            .overlay {
                                Circle().strokeBorder(Color.white.opacity(0.28), lineWidth: 1)
                            }
                            .shadow(color: .black.opacity(0.4), radius: 16, y: 8)
                    }
            }
            .buttonStyle(.plain)
            .accessibilityLabel("NFC")
        }
        .padding(.horizontal, 18)
        // Sit flush to home-indicator / system bar height
        .padding(.bottom, 2)
    }

    private func dockItem(_ item: DockTab, title: String, icon: String) -> some View {
        let selected = tab == item
        return Button {
            withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
                tab = item
            }
        } label: {
            VStack(spacing: 4) {
                Image(systemName: icon)
                    .font(.system(size: 18, weight: .medium))
                Text(title)
                    .font(.system(size: 10, weight: .medium))
            }
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 10)
            .background {
                if selected {
                    Capsule(style: .continuous)
                        .fill(Color.black.opacity(0.55))
                        .overlay {
                            Capsule(style: .continuous)
                                .strokeBorder(Color.white.opacity(0.12), lineWidth: 0.8)
                        }
                }
            }
            .padding(.horizontal, 4)
        }
        .buttonStyle(.plain)
    }
}
