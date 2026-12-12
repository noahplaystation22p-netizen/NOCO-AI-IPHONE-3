import SwiftUI
import SwiftData

struct CardShopSheet: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Query private var wallets: [WalletState]
    @State private var message = ""
    @State private var busy = false
    @State private var celebrateSkin: CardSkin?
    @State private var celebratePulse = false

    private var wallet: WalletState? { wallets.first }

    private var balance: Int {
        wallet?.balanceMinutes ?? PaymentService.shared.balance(in: modelContext)
    }

    private var maxPrice: Int {
        CardCatalog.all.map(\.priceMinutes).max() ?? 0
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
                    Text("\(balance) Min Guthaben")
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

            ScrollView(.vertical, showsIndicators: true) {
                LazyVStack(spacing: 20) {
                    ForEach(CardCatalog.all) { skin in
                        shopCard(skin)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 12)
                .padding(.bottom, 36)
            }

            if !message.isEmpty {
                Text(message)
                    .font(.system(size: 13, weight: .semibold, design: .rounded))
                    .foregroundStyle(TimepayTheme.accentCyan)
                    .padding(.bottom, 14)
                    .frame(maxWidth: .infinity)
            }
        }
        .background(TimepayTheme.backgroundTop.ignoresSafeArea())
        .preferredColorScheme(.dark)
        .overlay {
            if let skin = celebrateSkin {
                purchaseCelebration(skin)
            }
        }
    }

    private func shopCard(_ skin: CardSkin) -> some View {
        let owned = wallet?.ownsCard(skin.id) ?? (skin.id == "classic")
        let selected = (wallet?.selectedCardId ?? "classic") == skin.id
        let featured = skin.featured
        let canAfford = balance >= skin.priceMinutes
        let isTopTier = skin.priceMinutes == maxPrice && skin.priceMinutes > 0
        let canTap = !busy && (owned || canAfford)

        return VStack(spacing: 14) {
            if featured || isTopTier {
                HStack(spacing: 8) {
                    Text(featured ? "SIGNATURE" : "PREMIUM")
                        .font(.system(size: 10, weight: .bold, design: .rounded))
                        .tracking(2)
                        .foregroundStyle(skin.accent)
                    if isTopTier {
                        Text("· TEUERSTE KARTE")
                            .font(.system(size: 10, weight: .bold, design: .rounded))
                            .tracking(1.2)
                            .foregroundStyle(TimepayTheme.accentCyan)
                    }
                }
            }

            VirtualTimeCard(
                balance: balance,
                cardNumber: PaymentService.shared.cardNumber(in: modelContext),
                skinId: skin.id,
                allowsFlip: false,
                enablesMotion: false,
                animatesShine: false,
                onTap: nil
            )
            .scaleEffect(featured ? 1.03 : 1)
            .shadow(color: featured ? skin.accent.opacity(0.4) : .clear, radius: featured ? 24 : 0, y: 8)
            .allowsHitTesting(false)

            VStack(spacing: 4) {
                Text(skin.name)
                    .font(.system(size: featured ? 26 : 22, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                Text(skin.tagline)
                    .font(.system(size: 13, weight: .medium, design: .rounded))
                    .foregroundStyle(TimepayTheme.textSecondary)
                    .multilineTextAlignment(.center)
                if skin.id == "winter" {
                    Text("Einmalig 5 Min · Theme danach gratis umschalten")
                        .font(.system(size: 12, weight: .semibold, design: .rounded))
                        .foregroundStyle(TimepayTheme.accentCyan.opacity(0.9))
                }
                if isTopTier, !owned {
                    Text("\(skin.priceMinutes) Min · höchster Preis im Shop")
                        .font(.system(size: 12, weight: .semibold, design: .rounded))
                        .foregroundStyle(TimepayTheme.accentCyan.opacity(0.9))
                }
            }

            if skin.id == "winter", owned {
                Toggle(isOn: Binding(
                    get: { PaymentService.shared.settings(in: modelContext).winterThemeEnabled },
                    set: { WinterThemeStore.setEnabled($0, in: modelContext) }
                )) {
                    Text("Winter Theme aktivieren")
                        .font(.system(size: 14, weight: .semibold, design: .rounded))
                        .foregroundStyle(.white)
                }
                .tint(TimepayTheme.accentCyan)
            }

            Button {
                guard canTap else {
                    if !owned, !canAfford {
                        message = "Noch \(skin.priceMinutes - balance) Min für \(skin.name)"
                        PaymentHaptics.error()
                    }
                    return
                }
                Task { await buyOrSelect(skin, owned: owned) }
            } label: {
                Text(buttonTitle(owned: owned, selected: selected, price: skin.priceMinutes, canAfford: canAfford))
                    .font(.system(size: 16, weight: .bold, design: .rounded))
                    .foregroundStyle(buttonForeground(owned: owned, selected: selected, canAfford: canAfford, featured: featured))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .background {
                        Capsule().fill(buttonFill(owned: owned, selected: selected, canAfford: canAfford, featured: featured))
                    }
            }
            .buttonStyle(.plain)
            .opacity(busy ? 0.6 : 1)
            .disabled(busy)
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

    private func buttonTitle(owned: Bool, selected: Bool, price: Int, canAfford: Bool) -> String {
        if selected { return "Aktiv" }
        if owned { return "Diese Karte wählen" }
        if price == 0 { return "Kostenlos aktivieren" }
        if !canAfford { return "Zu wenig Guthaben · \(price) Min" }
        return "Für \(price) Min kaufen"
    }

    private func buttonForeground(owned: Bool, selected: Bool, canAfford: Bool, featured: Bool) -> Color {
        if selected { return .black }
        if owned { return .black }
        if !canAfford { return .white.opacity(0.55) }
        if featured { return .white }
        return .black
    }

    private func buttonFill(owned: Bool, selected: Bool, canAfford: Bool, featured: Bool) -> AnyShapeStyle {
        if selected || owned {
            return AnyShapeStyle(TimepayTheme.accentCyan)
        }
        if !canAfford {
            return AnyShapeStyle(Color.white.opacity(0.12))
        }
        if featured {
            return AnyShapeStyle(TimepayTheme.accentGradient)
        }
        return AnyShapeStyle(TimepayTheme.accentCyan)
    }

    @ViewBuilder
    private func purchaseCelebration(_ skin: CardSkin) -> some View {
        ZStack {
            Color.black.opacity(0.55).ignoresSafeArea()
            VStack(spacing: 18) {
                VirtualTimeCard(
                    balance: balance,
                    cardNumber: PaymentService.shared.cardNumber(in: modelContext),
                    skinId: skin.id,
                    allowsFlip: false,
                    enablesMotion: false,
                    animatesShine: true
                )
                .scaleEffect(celebratePulse ? 1.08 : 0.82)
                .rotation3DEffect(.degrees(celebratePulse ? 0 : -18), axis: (x: 0, y: 1, z: 0))
                .shadow(color: skin.accent.opacity(0.55), radius: celebratePulse ? 36 : 8, y: 12)

                Text("\(skin.name) freigeschaltet")
                    .font(.system(size: 22, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                Text("−\(skin.priceMinutes) Min · jetzt aktiv")
                    .font(.system(size: 14, weight: .medium, design: .rounded))
                    .foregroundStyle(TimepayTheme.accentCyan)
            }
            .padding(28)
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 28, style: .continuous))
            .padding(.horizontal, 28)
        }
        .transition(.opacity.combined(with: .scale(scale: 0.92)))
        .onAppear {
            celebratePulse = false
            withAnimation(.spring(response: 0.55, dampingFraction: 0.72)) {
                celebratePulse = true
            }
            PaymentSoundPlayer.shared.playSuccess()
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.85) {
                withAnimation(TimepayMotion.soft) { celebrateSkin = nil }
            }
        }
    }

    @MainActor
    private func buyOrSelect(_ skin: CardSkin, owned: Bool) async {
        busy = true
        defer { busy = false }
        if owned {
            guard PaymentService.shared.selectCard(id: skin.id, in: modelContext) else {
                message = "Karte nicht freigeschaltet"
                PaymentHaptics.error()
                return
            }
            message = "\(skin.name) aktiv"
            PaymentHaptics.soft()
            return
        }
        guard balance >= skin.priceMinutes else {
            message = "Noch \(skin.priceMinutes - balance) Min für \(skin.name)"
            PaymentHaptics.error()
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
            withAnimation(TimepayMotion.snappy) { celebrateSkin = skin }
        } else {
            PaymentHaptics.error()
        }
    }
}
