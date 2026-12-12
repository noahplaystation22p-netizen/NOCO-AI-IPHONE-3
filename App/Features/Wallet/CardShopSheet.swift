import SwiftUI
import SwiftData

struct CardShopSheet: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @State private var message = ""
    @State private var busy = false

    private var wallet: WalletState? {
        var d = FetchDescriptor<WalletState>()
        d.fetchLimit = 1
        return try? modelContext.fetch(d).first
    }

    private var balance: Int {
        PaymentService.shared.balance(in: modelContext)
    }

    var body: some View {
        VStack(spacing: 0) {
            Capsule()
                .fill(Color.white.opacity(0.28))
                .frame(width: 40, height: 5)
                .padding(.top, 10)
                .padding(.bottom, 12)

            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Karten-Shop")
                        .font(.system(size: 24, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                    Text("\(balance) Min Guthaben · vertikal scrollen")
                        .font(.system(size: 13, weight: .medium, design: .rounded))
                        .foregroundStyle(TimepayTheme.textSecondary)
                        .contentTransition(.numericText())
                }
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
            .padding(.horizontal, 22)
            .padding(.bottom, 8)

            ScrollView(.vertical, showsIndicators: false) {
                LazyVStack(spacing: 22) {
                    ForEach(CardCatalog.all) { skin in
                        shopCard(skin)
                            .id(skin.id)
                    }
                }
                .scrollTargetLayout()
                .padding(.horizontal, 20)
                .padding(.vertical, 12)
                .padding(.bottom, 28)
            }
            .scrollTargetBehavior(.viewAligned)
            .safeAreaInset(edge: .bottom) {
                if !message.isEmpty {
                    Text(message)
                        .font(.system(size: 13, weight: .semibold, design: .rounded))
                        .foregroundStyle(TimepayTheme.accentCyan)
                        .padding(.bottom, 12)
                        .frame(maxWidth: .infinity)
                        .background(TimepayTheme.backgroundTop.opacity(0.92))
                }
            }
        }
        .background(TimepayTheme.backgroundTop.ignoresSafeArea())
        .preferredColorScheme(.dark)
    }

    private func shopCard(_ skin: CardSkin) -> some View {
        let owned = wallet?.ownsCard(skin.id) ?? (skin.id == "classic")
        let selected = wallet?.selectedCardId == skin.id
        let featured = skin.featured

        return VStack(spacing: 14) {
            if featured {
                Text("SIGNATURE")
                    .font(.system(size: 10, weight: .bold, design: .rounded))
                    .tracking(2)
                    .foregroundStyle(skin.accent)
            }

            VirtualTimeCard(
                balance: balance,
                cardNumber: PaymentService.shared.cardNumber(in: modelContext),
                skinId: skin.id,
                allowsFlip: false,
                enablesMotion: false,
                onTap: nil
            )
            .scaleEffect(featured ? 1.04 : 1)
            .shadow(color: featured ? skin.accent.opacity(0.45) : .clear, radius: featured ? 28 : 0, y: 8)
            .allowsHitTesting(false)

            VStack(spacing: 4) {
                Text(skin.name)
                    .font(.system(size: featured ? 26 : 22, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                Text(skin.tagline)
                    .font(.system(size: 13, weight: .medium, design: .rounded))
                    .foregroundStyle(TimepayTheme.textSecondary)
                    .multilineTextAlignment(.center)
            }

            Button {
                Task { await buyOrSelect(skin, owned: owned) }
            } label: {
                Text(buttonTitle(owned: owned, selected: selected, price: skin.priceMinutes))
                    .font(.system(size: 16, weight: .bold, design: .rounded))
                    .foregroundStyle(featured && !owned ? .white : .black)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .background {
                        if featured && !owned {
                            Capsule().fill(TimepayTheme.accentGradient)
                        } else {
                            Capsule().fill(
                                (owned || balance >= skin.priceMinutes)
                                    ? TimepayTheme.accentCyan
                                    : Color.white.opacity(0.25)
                            )
                        }
                    }
            }
            .buttonStyle(GlassPrimaryButtonStyle())
            .disabled(busy || (!owned && balance < skin.priceMinutes))
        }
        .padding(16)
        .background {
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .fill(Color.white.opacity(featured ? 0.08 : 0.04))
                .overlay {
                    RoundedRectangle(cornerRadius: 28, style: .continuous)
                        .strokeBorder(
                            featured
                                ? AnyShapeStyle(TimepayTheme.accentGradient)
                                : AnyShapeStyle(Color.white.opacity(0.1)),
                            lineWidth: featured ? 1.4 : 1
                        )
                }
        }
    }

    private func buttonTitle(owned: Bool, selected: Bool, price: Int) -> String {
        if selected { return "Aktiv" }
        if owned { return "Auswählen" }
        if price == 0 { return "Kostenlos aktivieren" }
        return "Für \(price) Min kaufen"
    }

    @MainActor
    private func buyOrSelect(_ skin: CardSkin, owned: Bool) async {
        busy = true
        defer { busy = false }
        if owned {
            _ = PaymentService.shared.selectCard(id: skin.id, in: modelContext)
            message = "\(skin.name) aktiv"
            PaymentHaptics.soft()
            return
        }
        let ok = await BiometricAuth.authorizeSensitive(
            reason: "Karte „\(skin.name)“ für \(skin.priceMinutes) Min freischalten"
        )
        guard ok else {
            message = "\(BiometricAuth.biometryLabel) abgebrochen"
            PaymentHaptics.error()
            return
        }
        let result = PaymentService.shared.purchaseCard(id: skin.id, in: modelContext)
        message = result.message
        if result.success {
            PaymentHaptics.success()
        } else {
            PaymentHaptics.error()
        }
    }
}
