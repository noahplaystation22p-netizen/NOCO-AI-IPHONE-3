import SwiftUI
import SwiftData

struct LifeGardenHubView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @Query(sort: \GardenPlant.createdAt) private var plants: [GardenPlant]
    @AppStorage("timepay.lifegarden.introSeen") private var introSeen = false
    @State private var showIntro = false
    @State private var showShop = false
    @State private var toast = ""
    @State private var plantBounce = false
    @State private var fruitFall = false
    @State private var sway = false
    @State private var plantSpecies: String = "mint"
    @State private var nickname = ""
    @State private var autoWater = LifeGardenService.autoWaterEnabled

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

                    autoWaterCard
                    inventorySection
                    collectionSection
                    plantNewSection

                    Button {
                        showShop = true
                    } label: {
                        Label("Shop", systemImage: "bag.fill")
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
                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        showIntro = true
                    } label: {
                        Image(systemName: "questionmark.circle")
                            .foregroundStyle(TimepayTheme.accentCyan)
                    }
                }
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
            .sheet(isPresented: $showIntro) {
                LifeGardenIntroSheet {
                    introSeen = true
                    showIntro = false
                }
                .presentationDetents([.large])
            }
            .onAppear {
                LifeGardenService.tickGrowth(in: modelContext)
                autoWater = LifeGardenService.autoWaterEnabled
                if !introSeen { showIntro = true }
                if !reduceMotion {
                    withAnimation(.easeInOut(duration: 2.4).repeatForever(autoreverses: true)) {
                        sway = true
                    }
                }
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
                            .foregroundStyle(plant.canHarvest ? TimepayTheme.success : (plant.needsWater ? Color.orange : TimepayTheme.accentCyan))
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

                    GardenPlantVisual(
                        stage: plant.stage,
                        speciesId: plant.speciesId,
                        thirsty: plant.needsWater,
                        fruitReady: plant.canHarvest,
                        sway: sway && !reduceMotion,
                        bounce: plantBounce
                    )
                    .animation(.spring(response: 0.45, dampingFraction: 0.7), value: plant.stage.rawValue)

                    if plant.canHarvest || fruitFall {
                        ForEach(0..<5, id: \.self) { i in
                            Image(systemName: "circle.fill")
                                .font(.system(size: 8 + CGFloat(i % 3)))
                                .foregroundStyle(Color.orange.opacity(0.85))
                                .offset(
                                    x: CGFloat([-36, -18, 0, 18, 34][i]),
                                    y: fruitFall ? 70 : CGFloat([-8, 4, -14, 2, -6][i])
                                )
                                .opacity(fruitFall ? 0 : 1)
                                .animation(
                                    .easeIn(duration: 0.7).delay(Double(i) * 0.05),
                                    value: fruitFall
                                )
                        }
                    }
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
                        Text("Wachstum")
                            .font(.system(size: 11, weight: .bold, design: .rounded))
                            .foregroundStyle(TimepayTheme.textSecondary)
                        Spacer()
                        Text(stageProgressLabel(plant))
                            .font(.system(size: 11, weight: .bold, design: .rounded))
                            .foregroundStyle(TimepayTheme.accentCyan)
                    }
                    ProgressView(value: stageProgress(plant), total: 1)
                        .tint(TimepayTheme.accentCyan)

                    if plant.stage == .blooming {
                        HStack {
                            Text("Früchte")
                                .font(.system(size: 11, weight: .bold, design: .rounded))
                                .foregroundStyle(TimepayTheme.textSecondary)
                            Spacer()
                            Text("\(plant.fruitCharge)%")
                                .font(.system(size: 11, weight: .bold, design: .rounded))
                                .foregroundStyle(plant.canHarvest ? TimepayTheme.success : Color.orange)
                        }
                        ProgressView(value: Double(plant.fruitCharge), total: 100)
                            .tint(plant.canHarvest ? TimepayTheme.success : Color.orange)
                    }

                    if plant.needsWater {
                        Text("Dürstig — gießen (oder Auto-Gießen an)")
                            .font(.system(size: 12, weight: .semibold, design: .rounded))
                            .foregroundStyle(Color.orange)
                    } else if plant.canHarvest {
                        Text("Ernte bereit — Früchte abholen (+1 Min + Samen)")
                            .font(.system(size: 12, weight: .semibold, design: .rounded))
                            .foregroundStyle(TimepayTheme.success)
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
        if plant.stage == .blooming { return plant.stage.title }
        let next = GardenStage(rawValue: plant.stage.rawValue + 1) ?? .blooming
        let left = max(0, next.threshold - plant.growthPoints)
        return "noch \(left) · \(next.title)"
    }

    private func careActions(_ plant: GardenPlant) -> some View {
        VStack(spacing: 10) {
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
            if plant.canHarvest || plant.stage == .blooming {
                Button {
                    fruitFall = true
                    let r = LifeGardenService.harvest(plant, in: modelContext)
                    flash(r.message, ok: r.ok)
                    bounce()
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {
                        fruitFall = false
                    }
                } label: {
                    Label(plant.canHarvest ? "Ernten (+1 Min)" : "Ernte noch nicht reif", systemImage: "basket.fill")
                        .font(.system(size: 15, weight: .bold, design: .rounded))
                        .foregroundStyle(plant.canHarvest ? .black : .white.opacity(0.5))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 13)
                        .background(
                            plant.canHarvest ? TimepayTheme.success : Color.white.opacity(0.12),
                            in: Capsule()
                        )
                }
                .buttonStyle(GlassPrimaryButtonStyle())
                .disabled(!plant.canHarvest)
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

    private var autoWaterCard: some View {
        GlassCard(padding: 14, corner: 18) {
            Toggle(isOn: $autoWater) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Auto-Gießen")
                        .font(.system(size: 15, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                    Text("Kauft Wasser (5 Min) und gießt durstige Pflanzen — auch nach Gehalt.")
                        .font(.system(size: 12, weight: .medium, design: .rounded))
                        .foregroundStyle(TimepayTheme.textSecondary)
                }
            }
            .tint(TimepayTheme.accentCyan)
            .onChange(of: autoWater) { _, on in
                LifeGardenService.autoWaterEnabled = on
                if on {
                    let n = LifeGardenService.runAutoWaterIfNeeded(in: modelContext)
                    if n > 0 { flash("Auto-Gießen: \(n)×", ok: true) }
                }
            }
        }
    }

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
                        .rotationEffect(.degrees(sway ? 4 : -4))
                }
                Text("Starte mit einer Pflanze")
                    .font(.system(size: 24, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                Text("Shop → Samen + Erde + Topf kaufen → hier pflanzen. Bis zu 5 Pflanzen. Nichts stirbt.")
                    .font(.system(size: 14, weight: .medium, design: .rounded))
                    .foregroundStyle(TimepayTheme.textSecondary)
                    .multilineTextAlignment(.center)
                Button {
                    showShop = true
                } label: {
                    Text("Zum Shop")
                        .font(.system(size: 16, weight: .bold, design: .rounded))
                        .foregroundStyle(.black)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(TimepayTheme.accentCyan, in: Capsule())
                }
                .buttonStyle(GlassPrimaryButtonStyle())
                Button {
                    showIntro = true
                } label: {
                    Text("Kurze Einführung")
                        .font(.system(size: 14, weight: .semibold, design: .rounded))
                        .foregroundStyle(TimepayTheme.accentCyan)
                }
                .buttonStyle(.plain)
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
        let canPlant = plants.count < LifeGardenService.maxPlants
            && soil > 0 && pot > 0 && (seedMint + seedSun + seedFern) > 0

        return GlassCard(padding: 14, corner: 18) {
            VStack(alignment: .leading, spacing: 10) {
                Text("Neu pflanzen (\(plants.count)/\(LifeGardenService.maxPlants))")
                    .font(.system(size: 15, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                Text("1 Samen + 1 Erde + 1 Topf")
                    .font(.system(size: 12, weight: .medium, design: .rounded))
                    .foregroundStyle(TimepayTheme.textSecondary)

                Picker("Art", selection: $plantSpecies) {
                    if seedMint > 0 { Text("Minze ×\(seedMint)").tag("mint") }
                    if seedSun > 0 { Text("Sonne ×\(seedSun)").tag("sunflower") }
                    if seedFern > 0 { Text("Farn ×\(seedFern)").tag("fern") }
                    if seedMint + seedSun + seedFern == 0 {
                        Text("Kein Samen").tag("mint")
                    }
                }
                .pickerStyle(.segmented)

                TextField("Name (optional)", text: $nickname)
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
                                .foregroundStyle(.white)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3)
                                .background(
                                    Capsule()
                                        .fill(TimepayTheme.accentCyan.opacity(0.22))
                                        .overlay(Capsule().strokeBorder(TimepayTheme.accentCyan.opacity(0.4), lineWidth: 1))
                                )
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
                                        Text(LifeGardenService.statusLine(for: plant))
                                            .font(.system(size: 11, weight: .medium, design: .rounded))
                                            .foregroundStyle(TimepayTheme.textSecondary)
                                    }
                                    Spacer()
                                    if plant.isFeatured || featured?.id == plant.id {
                                        Text("Home")
                                            .font(.system(size: 11, weight: .bold, design: .rounded))
                                            .foregroundStyle(.white)
                                            .padding(.horizontal, 8)
                                            .padding(.vertical, 3)
                                            .background(Capsule().fill(TimepayTheme.success.opacity(0.85)))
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
        if ok {
            PaymentHaptics.success()
            PaymentSoundPlayer.shared.playSuccess()
        } else {
            PaymentHaptics.error()
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
            if toast == text { toast = "" }
        }
    }

    private func bounce() {
        guard !reduceMotion else { return }
        withAnimation(TimepayMotion.snappy) { plantBounce = true }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
            withAnimation(TimepayMotion.settle) { plantBounce = false }
        }
    }
}

// MARK: - Intro

private struct LifeGardenIntroSheet: View {
    var onDone: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var glow = false

    var body: some View {
        ZStack {
            LiquidGlassBackground()
            ScrollView(showsIndicators: false) {
                VStack(spacing: 20) {
                    ZStack {
                        Circle()
                            .fill(
                                RadialGradient(
                                    colors: [Color.green.opacity(0.35), Color.clear],
                                    center: .center,
                                    startRadius: 10,
                                    endRadius: 120
                                )
                            )
                            .frame(width: 200, height: 200)
                        Image(systemName: "leaf.fill")
                            .font(.system(size: 72, weight: .bold))
                            .foregroundStyle(TimepayTheme.accentCyan)
                            .scaleEffect(glow ? 1 : 0.8)
                            .symbolEffect(.pulse, options: .repeating.speed(0.4), isActive: !reduceMotion && glow)
                    }

                    Text("Life Garden — kurz erklärt")
                        .font(.system(size: 26, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                        .multilineTextAlignment(.center)

                    VStack(alignment: .leading, spacing: 12) {
                        tip("1. Shop", "Samen, Erde, Topf und Wasser mit Minuten kaufen.")
                        tip("2. Pflanzen", "Bis zu 5 Pflanzen. Gießen hält sie am Wachsen — nichts stirbt.")
                        tip("3. Auto-Gießen", "Optional: Wasser wird automatisch vom Guthaben gekauft.")
                        tip("4. Ernte", "Wenn sie groß genug ist und Früchte reif sind: +1 Min und +1 Samen.")
                        tip("5. Geduld", "Erste Ernte dauert Wochen. Gute Pflege = bessere Ernte.")
                    }

                    Button {
                        PaymentHaptics.soft()
                        onDone()
                    } label: {
                        Text("Los geht’s")
                            .font(.system(size: 16, weight: .bold, design: .rounded))
                            .foregroundStyle(.black)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                            .background(TimepayTheme.accentCyan, in: Capsule())
                    }
                    .buttonStyle(GlassPrimaryButtonStyle())
                    .padding(.top, 8)
                }
                .padding(22)
            }
        }
        .preferredColorScheme(.dark)
        .onAppear {
            withAnimation(TimepayMotion.bloom) { glow = true }
        }
    }

    private func tip(_ title: String, _ body: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.system(size: 15, weight: .bold, design: .rounded))
                .foregroundStyle(TimepayTheme.accentCyan)
            Text(body)
                .font(.system(size: 14, weight: .medium, design: .rounded))
                .foregroundStyle(TimepayTheme.textSecondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(Color.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}
