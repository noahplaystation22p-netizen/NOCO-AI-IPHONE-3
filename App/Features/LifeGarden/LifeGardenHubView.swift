import SwiftUI
import SwiftData

struct LifeGardenHubView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @Query(sort: \GardenPlant.createdAt) private var plants: [GardenPlant]
    @State private var showShop = false
    @State private var toast = ""
    @State private var plantBounce = false
    @State private var plantSpecies: String = "mint"
    @State private var nickname = ""

    private var featured: GardenPlant? {
        plants.first(where: \.isFeatured) ?? plants.last
    }

    private var waterQty: Int {
        LifeGardenService.inventoryQuantity("water.charge", in: modelContext)
    }

    private var fertilizerQty: Int {
        LifeGardenService.inventoryQuantity("fertilizer.basic", in: modelContext)
    }

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 18) {
                    if let plant = featured {
                        plantHero(plant)
                        careActions(plant)
                    } else {
                        emptyGarden
                    }

                    if !toast.isEmpty {
                        Text(toast)
                            .font(.system(size: 13, weight: .semibold, design: .rounded))
                            .foregroundStyle(TimepayTheme.success)
                    }

                    inventorySection
                    collectionSection
                    plantNewSection

                    Button {
                        showShop = true
                    } label: {
                        Label("Garten-Shop öffnen", systemImage: "bag.fill")
                            .font(.system(size: 16, weight: .bold, design: .rounded))
                            .foregroundStyle(.black)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                            .background(TimepayTheme.accentCyan, in: Capsule())
                    }
                    .buttonStyle(GlassPrimaryButtonStyle())
                }
                .padding(20)
                .padding(.bottom, 28)
            }
            .background {
                ZStack {
                    LiquidGlassBackground()
                    RadialGradient(
                        colors: [Color.green.opacity(0.18), Color.clear],
                        center: .top,
                        startRadius: 20,
                        endRadius: 320
                    )
                    .allowsHitTesting(false)
                }
                .ignoresSafeArea()
            }
            .navigationTitle("Life Garden")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Fertig") { dismiss() }
                        .foregroundStyle(TimepayTheme.accentCyan)
                }
            }
            .sheet(isPresented: $showShop) {
                LifeGardenShopView {
                    toast = "Inventar aktualisiert"
                }
                .presentationDetents([.large])
            }
            .onAppear {
                LifeGardenService.tickGrowth(in: modelContext)
            }
        }
        .preferredColorScheme(.dark)
    }

    // MARK: - Hero

    private func plantHero(_ plant: GardenPlant) -> some View {
        GlassCard(padding: 18, corner: 24) {
            VStack(spacing: 14) {
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(plant.displayName)
                            .font(.system(size: 22, weight: .bold, design: .rounded))
                            .foregroundStyle(.white)
                        Text(LifeGardenService.statusLine(for: plant))
                            .font(.system(size: 13, weight: .semibold, design: .rounded))
                            .foregroundStyle(plant.needsWater ? Color.orange : TimepayTheme.accentCyan)
                    }
                    Spacer()
                    Text("Stufe \(plant.stage.rawValue + 1)/5")
                        .font(.system(size: 12, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(
                            Capsule()
                                .fill(TimepayTheme.accentCyan.opacity(0.22))
                                .overlay(Capsule().strokeBorder(TimepayTheme.accentCyan.opacity(0.45), lineWidth: 1))
                        )
                }

                ZStack {
                    Circle()
                        .fill(
                            RadialGradient(
                                colors: [Color.green.opacity(0.28), Color.clear],
                                center: .center,
                                startRadius: 10,
                                endRadius: 110
                            )
                        )
                        .frame(width: 200, height: 200)
                    Image(systemName: plant.stageSymbol)
                        .font(.system(size: 72, weight: .semibold))
                        .foregroundStyle(
                            LinearGradient(
                                colors: [Color.green, TimepayTheme.accentCyan],
                                startPoint: .bottom,
                                endPoint: .top
                            )
                        )
                        .symbolEffect(.pulse, options: .repeating.speed(0.35), isActive: !reduceMotion && !plant.needsWater)
                        .scaleEffect(plantBounce ? 1.08 : 1)
                }
                .frame(height: 180)

                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text("Wasser")
                            .font(.system(size: 11, weight: .bold, design: .rounded))
                            .foregroundStyle(TimepayTheme.textSecondary)
                        Spacer()
                        Text("\(plant.waterLevel)%")
                            .font(.system(size: 11, weight: .bold, design: .rounded))
                            .foregroundStyle(plant.needsWater ? Color.orange : TimepayTheme.accentCyan)
                    }
                    ProgressView(value: Double(min(100, plant.waterLevel)), total: 100)
                        .tint(plant.needsWater ? Color.orange : TimepayTheme.accentCyan)

                    HStack {
                        Text("Wachstum · \(plant.stage.title)")
                            .font(.system(size: 11, weight: .bold, design: .rounded))
                            .foregroundStyle(TimepayTheme.textSecondary)
                        Spacer()
                        Text(stageProgressLabel(plant))
                            .font(.system(size: 11, weight: .bold, design: .rounded))
                            .foregroundStyle(TimepayTheme.accentCyan)
                    }
                    ProgressView(value: stageProgress(plant), total: 1)
                        .tint(TimepayTheme.accentCyan)

                    if plant.needsWater {
                        Text("Dürstig — gießen für +1 Min Pflegebonus (1×/Tag)")
                            .font(.system(size: 12, weight: .semibold, design: .rounded))
                            .foregroundStyle(Color.orange)
                    }
                }
            }
        }
    }

    private func stageProgress(_ plant: GardenPlant) -> Double {
        let current = plant.stage.threshold
        let nextStage = GardenStage(rawValue: min(GardenStage.blooming.rawValue, plant.stage.rawValue + 1)) ?? .blooming
        let next = nextStage.threshold
        if plant.stage == .blooming { return 1 }
        let span = max(1, next - current)
        return min(1, Double(plant.growthPoints - current) / Double(span))
    }

    private func stageProgressLabel(_ plant: GardenPlant) -> String {
        if plant.stage == .blooming { return "Max" }
        let next = GardenStage(rawValue: plant.stage.rawValue + 1) ?? .blooming
        let left = max(0, next.threshold - plant.growthPoints)
        return "noch \(left)"
    }

    private func careActions(_ plant: GardenPlant) -> some View {
        HStack(spacing: 10) {
            careButton(
                title: "Gießen",
                subtitle: "×\(waterQty)",
                icon: "drop.fill",
                disabled: waterQty == 0
            ) {
                let r = LifeGardenService.water(plant, in: modelContext)
                flash(r.message, ok: r.ok)
                bounce()
            }
            careButton(
                title: "Düngen",
                subtitle: "×\(fertilizerQty)",
                icon: "sparkles",
                disabled: fertilizerQty == 0
            ) {
                let r = LifeGardenService.fertilize(plant, in: modelContext)
                flash(r.message, ok: r.ok)
                bounce()
            }
        }
    }

    private func careButton(
        title: String,
        subtitle: String,
        icon: String,
        disabled: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            VStack(spacing: 6) {
                Image(systemName: icon)
                    .font(.system(size: 18, weight: .semibold))
                Text(title)
                    .font(.system(size: 14, weight: .bold, design: .rounded))
                Text(subtitle)
                    .font(.system(size: 11, weight: .medium, design: .rounded))
                    .opacity(0.75)
            }
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .contentShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .modifier(LiquidGlassPanel(corner: 18, interactive: true))
        }
        .buttonStyle(GlassPrimaryButtonStyle())
        .disabled(disabled)
        .opacity(disabled ? 0.45 : 1)
    }

    // MARK: - Empty / plant new

    private var emptyGarden: some View {
        GlassCard(padding: 22, corner: 24) {
            VStack(spacing: 16) {
                ZStack {
                    Circle()
                        .fill(
                            RadialGradient(
                                colors: [Color.green.opacity(0.3), Color.clear],
                                center: .center,
                                startRadius: 8,
                                endRadius: 90
                            )
                        )
                        .frame(width: 160, height: 160)
                    Image(systemName: "leaf.fill")
                        .font(.system(size: 64, weight: .semibold))
                        .foregroundStyle(
                            LinearGradient(
                                colors: [Color.green, TimepayTheme.accentCyan],
                                startPoint: .bottom,
                                endPoint: .top
                            )
                        )
                }
                Text("Dein Garten wartet")
                    .font(.system(size: 24, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                Text("Samen + Erde + Topf im Shop — dann hier pflanzen. Chill: nichts stirbt. 1–2 Min Pflege reichen.")
                    .font(.system(size: 14, weight: .medium, design: .rounded))
                    .foregroundStyle(TimepayTheme.textSecondary)
                    .multilineTextAlignment(.center)
                Button {
                    showShop = true
                } label: {
                    Text("Shop öffnen")
                        .font(.system(size: 16, weight: .bold, design: .rounded))
                        .foregroundStyle(.black)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(TimepayTheme.accentCyan, in: Capsule())
                }
                .buttonStyle(GlassPrimaryButtonStyle())
            }
            .frame(maxWidth: .infinity)
        }
    }

    private var plantNewSection: some View {
        let seedMint = LifeGardenService.inventoryQuantity("seed.mint", in: modelContext)
        let seedSun = LifeGardenService.inventoryQuantity("seed.sunflower", in: modelContext)
        let seedFern = LifeGardenService.inventoryQuantity("seed.fern", in: modelContext)
        let soil = LifeGardenService.inventoryQuantity("soil.basic", in: modelContext)
        let pot = LifeGardenService.inventoryQuantity("pot.clay", in: modelContext)
        let canPlant = soil > 0 && pot > 0 && (seedMint + seedSun + seedFern) > 0

        return GlassCard(padding: 14, corner: 18) {
            VStack(alignment: .leading, spacing: 10) {
                Text("Neu pflanzen")
                    .font(.system(size: 15, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                Text("Braucht 1 Samen + 1 Erde + 1 Topf")
                    .font(.system(size: 12, weight: .medium, design: .rounded))
                    .foregroundStyle(TimepayTheme.textSecondary)

                Picker("Art", selection: $plantSpecies) {
                    if seedMint > 0 { Text("Zeitminze (×\(seedMint))").tag("mint") }
                    if seedSun > 0 { Text("Sonnenfokus (×\(seedSun))").tag("sunflower") }
                    if seedFern > 0 { Text("Fokusfarn (×\(seedFern))").tag("fern") }
                    if seedMint + seedSun + seedFern == 0 {
                        Text("Kein Samen").tag("mint")
                    }
                }
                .pickerStyle(.segmented)

                TextField("Spitzname (optional)", text: $nickname)
                    .textFieldStyle(.plain)
                    .padding(10)
                    .background(Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 12))
                    .foregroundStyle(.white)

                Button {
                    let r = LifeGardenService.plantSeed(
                        speciesId: plantSpecies,
                        nickname: nickname,
                        in: modelContext
                    )
                    flash(r.message, ok: r.ok)
                    if r.ok { nickname = "" }
                } label: {
                    Text("Pflanzen")
                        .font(.system(size: 15, weight: .bold, design: .rounded))
                        .foregroundStyle(.black)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(canPlant ? TimepayTheme.accentCyan : Color.white.opacity(0.2), in: Capsule())
                }
                .buttonStyle(GlassPrimaryButtonStyle())
                .disabled(!canPlant)
            }
        }
    }

    private var inventorySection: some View {
        let rows = LifeGardenService.inventoryRows(in: modelContext)
        return GlassCard(padding: 14, corner: 18) {
            VStack(alignment: .leading, spacing: 8) {
                Text("Inventar")
                    .font(.system(size: 15, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                if rows.isEmpty {
                    Text("Leer — öffne den Shop.")
                        .font(.system(size: 13, weight: .medium, design: .rounded))
                        .foregroundStyle(TimepayTheme.textSecondary)
                } else {
                    ForEach(rows, id: \.id) { row in
                        let title = LifeGardenCatalog.item(row.itemId)?.title ?? row.itemId
                        HStack {
                            Text(title)
                                .font(.system(size: 13, weight: .semibold, design: .rounded))
                                .foregroundStyle(.white)
                            Spacer()
                            Text("×\(row.quantity)")
                                .font(.system(size: 13, weight: .bold, design: .rounded))
                                .foregroundStyle(TimepayTheme.accentCyan)
                        }
                    }
                }
            }
        }
    }

    private var collectionSection: some View {
        Group {
            if plants.count > 1 {
                GlassCard(padding: 14, corner: 18) {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Sammlung")
                            .font(.system(size: 15, weight: .bold, design: .rounded))
                            .foregroundStyle(.white)
                        ForEach(plants, id: \.id) { plant in
                            Button {
                                let r = LifeGardenService.setFeatured(plant, in: modelContext)
                                flash(r.message, ok: r.ok)
                            } label: {
                                HStack {
                                    Image(systemName: plant.stageSymbol)
                                        .foregroundStyle(TimepayTheme.accentCyan)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(plant.displayName)
                                            .font(.system(size: 14, weight: .semibold, design: .rounded))
                                            .foregroundStyle(.white)
                                        Text(plant.stage.title)
                                            .font(.system(size: 11, weight: .medium, design: .rounded))
                                            .foregroundStyle(TimepayTheme.textSecondary)
                                    }
                                    Spacer()
                                    if plant.isFeatured || featured?.id == plant.id {
                                        Text("Home")
                                            .font(.system(size: 11, weight: .bold, design: .rounded))
                                            .foregroundStyle(TimepayTheme.success)
                                    }
                                }
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
        }
    }

    private func flash(_ text: String, ok: Bool) {
        toast = text
        if ok { PaymentHaptics.success() } else { PaymentHaptics.warning() }
    }

    private func bounce() {
        guard !reduceMotion else { return }
        withAnimation(TimepayMotion.snappy) { plantBounce = true }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
            withAnimation(TimepayMotion.settle) { plantBounce = false }
        }
    }
}
