import SwiftUI
import SwiftData

struct LifeGardenShopView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    var onPurchased: (() -> Void)? = nil

    @State private var toast = ""
    @State private var busyId: String?

    private var balance: Int {
        PaymentService.shared.balance(in: modelContext)
    }

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 14) {
                    Text("Minuten = Währung. Für eine neue Pflanze brauchst du Samen + Erde + Topf. Wasser zum Gießen. Nichts stirbt — ohne Wasser wächst sie nur langsamer.")
                        .font(.system(size: 13, weight: .medium, design: .rounded))
                        .foregroundStyle(TimepayTheme.textSecondary)

                    Text("Tipp: Auto-Gießen im Garten kauft Wasser von allein (5 Min).")
                        .font(.system(size: 12, weight: .semibold, design: .rounded))
                        .foregroundStyle(TimepayTheme.accentCyan)

                    HStack {
                        Text("Guthaben")
                            .font(.system(size: 13, weight: .semibold, design: .rounded))
                            .foregroundStyle(TimepayTheme.textSecondary)
                        Spacer()
                        Text("\(balance) Min")
                            .font(.system(size: 16, weight: .bold, design: .rounded))
                            .foregroundStyle(TimepayTheme.accentCyan)
                            .monospacedDigit()
                    }

                    ForEach(LifeGardenCatalog.items) { item in
                        shopRow(item)
                    }

                    if !toast.isEmpty {
                        Text(toast)
                            .font(.system(size: 13, weight: .semibold, design: .rounded))
                            .foregroundStyle(TimepayTheme.success)
                    }
                }
                .padding(20)
            }
            .background(TimepayTheme.backgroundTop.ignoresSafeArea())
            .navigationTitle("Garten-Shop")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Fertig") { dismiss() }
                        .foregroundStyle(TimepayTheme.accentCyan)
                }
            }
        }
        .preferredColorScheme(.dark)
    }

    private func shopRow(_ item: GardenCatalogItem) -> some View {
        let owned = LifeGardenService.inventoryQuantity(item.id, in: modelContext)
        return GlassCard(padding: 14, corner: 18) {
            HStack(spacing: 12) {
                Image(systemName: item.systemImage)
                    .font(.system(size: 22, weight: .semibold))
                    .foregroundStyle(TimepayTheme.accentCyan)
                    .frame(width: 36)
                VStack(alignment: .leading, spacing: 3) {
                    Text(item.title)
                        .font(.system(size: 15, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                    Text(item.subtitle)
                        .font(.system(size: 12, weight: .medium, design: .rounded))
                        .foregroundStyle(TimepayTheme.textSecondary)
                    if owned > 0 {
                        Text("Inventar: \(owned)")
                            .font(.system(size: 11, weight: .semibold, design: .rounded))
                            .foregroundStyle(TimepayTheme.success)
                    }
                }
                Spacer(minLength: 8)
                Button {
                    buy(item)
                } label: {
                    Text("\(item.priceMinutes) Min")
                        .font(.system(size: 13, weight: .bold, design: .rounded))
                        .foregroundStyle(.black)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(
                            balance >= item.priceMinutes ? TimepayTheme.accentCyan : Color.white.opacity(0.2),
                            in: Capsule()
                        )
                }
                .buttonStyle(.plain)
                .disabled(busyId != nil || balance < item.priceMinutes)
            }
        }
    }

    private func buy(_ item: GardenCatalogItem) {
        busyId = item.id
        let result = LifeGardenService.buy(itemId: item.id, in: modelContext)
        busyId = nil
        toast = result.message
        if result.ok {
            PaymentHaptics.success()
            onPurchased?()
        } else {
            PaymentHaptics.warning()
        }
    }
}
