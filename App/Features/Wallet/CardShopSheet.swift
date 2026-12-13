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
    @State private var celebrateWinter = false
    @State private var winterOn = false
    @State private var winterOwned = false
    @State private var cardNumber = ""
    @State private var contentReady = false
    @State private var selectedPulse = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var wallet: WalletState? { wallets.first }

    private var balance: Int {
        wallet?.balanceMinutes ?? PaymentService.shared.balance(in: modelContext)
    }

    private var selectedId: String {
        let raw = wallet?.selectedCardId ?? "classic"
        return raw == "winter" ? "classic" : raw
    }

    private var shopSkins: [CardSkin] { CardCatalog.all }

    var body: some View {
        ZStack {
            LiquidGlassBackground(winterEnabled: winterOn)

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
                    Button { dismiss() } label: {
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

                if contentReady {
                    ScrollView(.vertical, showsIndicators: true) {
                        LazyVStack(spacing: 16, pinnedViews: []) {
                            winterEditionPanel

                            ForEach(shopSkins) { skin in
                                shopCard(skin)
                            }
                        }
                        .padding(.horizontal, 20)
                        .padding(.vertical, 12)
                        .padding(.bottom, 36)
                    }
                } else {
                    ProgressView()
                        .tint(TimepayTheme.accentCyan)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }

                if !message.isEmpty {
                    Text(message)
                        .font(.system(size: 13, weight: .semibold, design: .rounded))
                        .foregroundStyle(TimepayTheme.accentCyan)
                        .padding(.bottom, 14)
                        .frame(maxWidth: .infinity)
                }
            }
        }
        .preferredColorScheme(.dark)
        .environment(\.winterAtmosphere, winterOn)
        .onAppear {
            WinterSnowController.shared.pause()
            refreshShopFlags()
            if wallet?.selectedCardId == "winter" {
                _ = PaymentService.shared.selectCard(id: "classic", in: modelContext)
            }
            // Defer heavy list until after the sheet presentation animation.
            DispatchQueue.main.async {
                contentReady = true
            }
            guard !reduceMotion else { return }
            withAnimation(.easeInOut(duration: 1.35).repeatForever(autoreverses: true)) {
                selectedPulse = true
            }
        }
        .onDisappear {
            WinterSnowController.shared.resume()
        }
        .overlay {
            if let skin = celebrateSkin {
                purchaseCelebration(skin)
            } else if celebrateWinter {
                winterCelebration
            }
        }
    }

    private func refreshShopFlags() {
        let settings = PaymentService.shared.settings(in: modelContext)
        WinterThemeStore.syncOwnership(from: wallet, settings: settings)
        winterOwned = settings.winterThemeOwned || (wallet?.ownsCard("winter") == true)
        winterOn = winterOwned && settings.winterThemeEnabled
        cardNumber = wallet?.cardNumber ?? PaymentService.shared.cardNumber(in: modelContext)
    }

    // MARK: - Winter panel (top)

    private var winterEditionPanel: some View {
        let price = CardCatalog.winterThemePriceMinutes
        let canAfford = balance >= price

        return VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Image(systemName: "snowflake")
                    .foregroundStyle(TimepayTheme.accentCyan)
                Text("WINTER EDITION")
                    .font(.system(size: 11, weight: .bold, design: .rounded))
                    .tracking(1.6)
                    .foregroundStyle(TimepayTheme.accentCyan)
                Spacer()
            }

            Text("Deine gewählte Karte wirkt eingefroren — mit Schnee im Hintergrund.")
                .font(.system(size: 14, weight: .medium, design: .rounded))
                .foregroundStyle(TimepayTheme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)

            // Preview: current selection with frost (static — no TimelineView).
            shopCardPreview(skinId: selectedId, frosted: true)
                .frame(height: 132)
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))

            if winterOwned {
                Toggle(isOn: Binding(
                    get: { winterOn },
                    set: { on in
                        WinterThemeStore.setEnabled(on, in: modelContext)
                        winterOn = on
                    }
                )) {
                    Text("Winter Theme aktiv")
                        .font(.system(size: 15, weight: .semibold, design: .rounded))
                        .foregroundStyle(.white)
                }
                .tint(TimepayTheme.accentCyan)
            } else {
                Button {
                    Task { await buyWinter() }
                } label: {
                    Text(canAfford ? "Für \(price) Min freischalten" : "Zu wenig Guthaben · \(price) Min")
                        .font(.system(size: 16, weight: .bold, design: .rounded))
                        .foregroundStyle(canAfford ? .black : .white.opacity(0.55))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background {
                            Capsule().fill(canAfford ? AnyShapeStyle(TimepayTheme.accentCyan) : AnyShapeStyle(Color.white.opacity(0.12)))
                        }
                }
                .buttonStyle(.plain)
                .disabled(busy || !canAfford)
            }
        }
        .padding(16)
        .background {
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(Color.white.opacity(0.07))
                .overlay {
                    RoundedRectangle(cornerRadius: 24, style: .continuous)
                        .strokeBorder(
                            LinearGradient(
                                colors: [Color.white.opacity(0.45), TimepayTheme.accentCyan.opacity(0.35), Color.white.opacity(0.1)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            lineWidth: 1.2
                        )
                }
        }
    }

    // MARK: - Skin rows

    private func shopCard(_ skin: CardSkin) -> some View {
        let owned = wallet?.ownsCard(skin.id) ?? (skin.id == "classic")
        let selected = selectedId == skin.id
        let featured = skin.featured
        let canAfford = balance >= skin.priceMinutes
        let canTap = !busy && (owned || canAfford)

        return VStack(spacing: 12) {
            if featured {
                Text("SIGNATURE")
                    .font(.system(size: 10, weight: .bold, design: .rounded))
                    .tracking(2)
                    .foregroundStyle(skin.accent)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }

            // Only frost the active skin preview — list stays light (no hang).
            shopCardPreview(skinId: skin.id, frosted: winterOn && selected)
                .frame(height: 140)
                .scaleEffect(selected && !reduceMotion ? (selectedPulse ? 1.028 : 0.992) : 1)
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .strokeBorder(
                            selected ? TimepayTheme.accentCyan.opacity(0.85) : Color.clear,
                            lineWidth: 2
                        )
                }
                .allowsHitTesting(false)

            HStack(spacing: 8) {
                if selected {
                    Text("Aktiv")
                        .font(.system(size: 11, weight: .bold, design: .rounded))
                        .foregroundStyle(.black)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(TimepayTheme.accentCyan, in: Capsule())
                } else if owned {
                    Text("Besitzt")
                        .font(.system(size: 11, weight: .bold, design: .rounded))
                        .foregroundStyle(TimepayTheme.textSecondary)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(Color.white.opacity(0.14), in: Capsule())
                } else {
                    Text(skin.priceMinutes == 0 ? "Kostenlos" : "\(skin.priceMinutes) Min")
                        .font(.system(size: 11, weight: .bold, design: .rounded))
                        .foregroundStyle(canAfford ? TimepayTheme.accentCyan : TimepayTheme.textSecondary)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(Color.white.opacity(0.08), in: Capsule())
                }
                Spacer()
            }

            VStack(spacing: 4) {
                Text(skin.name)
                    .font(.system(size: featured ? 24 : 20, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                Text(skin.tagline)
                    .font(.system(size: 13, weight: .medium, design: .rounded))
                    .foregroundStyle(TimepayTheme.textSecondary)
                    .multilineTextAlignment(.center)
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
        .padding(14)
        .background {
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(Color.white.opacity(selected ? 0.09 : (featured ? 0.07 : 0.04)))
                .overlay {
                    RoundedRectangle(cornerRadius: 24, style: .continuous)
                        .strokeBorder(
                            selected
                                ? AnyShapeStyle(TimepayTheme.accentCyan.opacity(0.55))
                                : (featured
                                    ? AnyShapeStyle(TimepayTheme.accentGradient)
                                    : AnyShapeStyle(Color.white.opacity(0.1))),
                            lineWidth: selected || featured ? 1.3 : 1
                        )
                }
        }
    }

    private func shopCardPreview(skinId: String, frosted: Bool) -> some View {
        ShopCardPreview(
            balance: balance,
            cardNumber: cardNumber,
            skinId: skinId,
            frosted: frosted
        )
        .frame(maxWidth: 320)
        .frame(maxHeight: 140)
    }

    private func buttonTitle(owned: Bool, selected: Bool, price: Int, canAfford: Bool) -> String {
        if selected { return "Aktiv" }
        if owned { return "Diese Karte wählen" }
        if price == 0 { return "Kostenlos aktivieren" }
        if !canAfford { return "Zu wenig Guthaben · \(price) Min" }
        return "Für \(price) Min kaufen"
    }

    private func buttonForeground(owned: Bool, selected: Bool, canAfford: Bool, featured: Bool) -> Color {
        if selected || owned { return .black }
        if !canAfford { return .white.opacity(0.55) }
        if featured { return .white }
        return .black
    }

    private func buttonFill(owned: Bool, selected: Bool, canAfford: Bool, featured: Bool) -> AnyShapeStyle {
        if selected || owned { return AnyShapeStyle(TimepayTheme.accentCyan) }
        if !canAfford { return AnyShapeStyle(Color.white.opacity(0.12)) }
        if featured { return AnyShapeStyle(TimepayTheme.accentGradient) }
        return AnyShapeStyle(TimepayTheme.accentCyan)
    }

    @ViewBuilder
    private var winterCelebration: some View {
        ZStack {
            Color.black.opacity(0.55).ignoresSafeArea()
            VStack(spacing: 14) {
                Image(systemName: "snowflake")
                    .font(.system(size: 40, weight: .semibold))
                    .foregroundStyle(TimepayTheme.accentCyan)
                    .symbolEffect(.pulse, options: .repeating.speed(0.4), isActive: true)
                Text("Winter Edition")
                    .font(.system(size: 22, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                Text("Deine Karte ist jetzt eingefroren")
                    .font(.system(size: 14, weight: .medium, design: .rounded))
                    .foregroundStyle(TimepayTheme.textSecondary)
            }
            .padding(28)
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 28, style: .continuous))
        }
        .transition(.opacity)
        .onAppear {
            PaymentSoundPlayer.shared.playSuccess()
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.7) {
                withAnimation(TimepayMotion.soft) { celebrateWinter = false }
            }
        }
    }

    @ViewBuilder
    private func purchaseCelebration(_ skin: CardSkin) -> some View {
        ZStack {
            Color.black.opacity(0.55).ignoresSafeArea()
            VStack(spacing: 18) {
                ShopCardPreview(
                    balance: balance,
                    cardNumber: cardNumber,
                    skinId: skin.id,
                    frosted: winterOn
                )
                .frame(maxHeight: 150)
                .scaleEffect(celebratePulse ? 1.06 : 0.86)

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
    private func buyWinter() async {
        busy = true
        defer { busy = false }
        let price = CardCatalog.winterThemePriceMinutes
        guard balance >= price else {
            message = "Noch \(price - balance) Min für Winter Edition"
            PaymentHaptics.error()
            return
        }
        let ok = await BiometricAuth.authorizeSensitive(
            reason: "Winter Edition für \(price) Min freischalten"
        )
        guard ok else {
            message = "\(BiometricAuth.biometryLabel) abgebrochen"
            PaymentHaptics.error()
            return
        }
        let result = PaymentService.shared.purchaseWinterTheme(in: modelContext)
        message = result.message
        if result.success {
            refreshShopFlags()
            PaymentHaptics.success()
            withAnimation(TimepayMotion.snappy) { celebrateWinter = true }
        } else {
            PaymentHaptics.error()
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
