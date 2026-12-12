import SwiftUI
import SwiftData

struct CardShopSheet: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @State private var page = 0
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
        VStack(spacing: 18) {
            Capsule()
                .fill(Color.white.opacity(0.28))
                .frame(width: 40, height: 5)
                .padding(.top, 10)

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

            TabView(selection: $page) {
                ForEach(Array(CardCatalog.all.enumerated()), id: \.element.id) { index, skin in
                    shopPage(skin)
                        .tag(index)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .always))
            .frame(height: 360)

            if !message.isEmpty {
                Text(message)
                    .font(.system(size: 13, weight: .semibold, design: .rounded))
                    .foregroundStyle(TimepayTheme.accentCyan)
            }

            Spacer(minLength: 0)
        }
        .background(TimepayTheme.backgroundTop.ignoresSafeArea())
        .preferredColorScheme(.dark)
        .onAppear {
            if let id = wallet?.selectedCardId,
               let idx = CardCatalog.all.firstIndex(where: { $0.id == id }) {
                page = idx
            }
        }
    }

    private func shopPage(_ skin: CardSkin) -> some View {
        let owned = wallet?.ownsCard(skin.id) ?? (skin.id == "classic")
        let selected = wallet?.selectedCardId == skin.id

        return VStack(spacing: 16) {
            VirtualTimeCard(
                balance: balance,
                cardNumber: PaymentService.shared.cardNumber(in: modelContext),
                skinId: skin.id,
                allowsFlip: false,
                onTap: nil
            )
            .padding(.horizontal, 28)

            VStack(spacing: 4) {
                Text(skin.name)
                    .font(.system(size: 22, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                Text(skin.tagline)
                    .font(.system(size: 13, weight: .medium, design: .rounded))
                    .foregroundStyle(TimepayTheme.textSecondary)
            }

            Button {
                Task { await buyOrSelect(skin, owned: owned) }
            } label: {
                Text(buttonTitle(owned: owned, selected: selected, price: skin.priceMinutes))
                    .font(.system(size: 16, weight: .bold, design: .rounded))
                    .foregroundStyle(.black)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .background(
                        (owned || balance >= skin.priceMinutes) ? TimepayTheme.accentCyan : Color.white.opacity(0.25),
                        in: Capsule()
                    )
            }
            .buttonStyle(GlassPrimaryButtonStyle())
            .disabled(busy || (!owned && balance < skin.priceMinutes))
            .padding(.horizontal, 28)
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
