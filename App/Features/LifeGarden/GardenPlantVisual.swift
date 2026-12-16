import SwiftUI

/// Drawn plant (stem + leaves + bud) for each growth stage — not a bare SF Symbol circle.
struct GardenPlantVisual: View {
    var stage: GardenStage
    var speciesId: String
    var thirsty: Bool
    var fruitReady: Bool
    var sway: Bool
    var bounce: Bool

    private var leafTint: Color {
        switch speciesId {
        case "sunflower": return Color(red: 0.45, green: 0.72, blue: 0.22)
        case "fern": return Color(red: 0.22, green: 0.55, blue: 0.38)
        default: return Color(red: 0.28, green: 0.72, blue: 0.42)
        }
    }

    private var accentTint: Color {
        switch speciesId {
        case "sunflower": return Color.orange
        case "fern": return TimepayTheme.accentCyan
        default: return Color.green
        }
    }

    var body: some View {
        ZStack {
            // Soft ground glow
            Ellipse()
                .fill(
                    RadialGradient(
                        colors: [leafTint.opacity(0.28), Color.clear],
                        center: .center,
                        startRadius: 8,
                        endRadius: 100
                    )
                )
                .frame(width: 200, height: 160)
                .offset(y: 36)

            // Soil mound
            Capsule()
                .fill(
                    LinearGradient(
                        colors: [
                            Color(red: 0.35, green: 0.24, blue: 0.14),
                            Color(red: 0.22, green: 0.14, blue: 0.08)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .frame(width: 92, height: 22)
                .offset(y: 62)

            plantBody
                .rotationEffect(.degrees(sway ? 3.5 : -3.5))
                .scaleEffect(bounce ? 1.08 : 1)
                .offset(y: stage == .seed ? 28 : (stage == .seedling ? 10 : 0))
        }
        .frame(height: 180)
        .accessibilityLabel(stage.title)
    }

    @ViewBuilder
    private var plantBody: some View {
        switch stage {
        case .seed:
            seedView
        case .seedling:
            seedlingView
        case .small:
            smallPlantView
        case .mature:
            matureView
        case .blooming:
            bloomingView
        }
    }

    private var seedView: some View {
        ZStack {
            Capsule()
                .fill(
                    LinearGradient(
                        colors: [Color(red: 0.55, green: 0.38, blue: 0.18), Color(red: 0.32, green: 0.2, blue: 0.08)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .frame(width: 28, height: 36)
                .overlay(
                    Capsule()
                        .strokeBorder(Color.white.opacity(0.25), lineWidth: 1)
                )
            // Seed highlight
            Ellipse()
                .fill(Color.white.opacity(0.35))
                .frame(width: 8, height: 14)
                .offset(x: -4, y: -4)
        }
        .offset(y: 40)
    }

    private var seedlingView: some View {
        ZStack {
            Capsule()
                .fill(leafTint.opacity(0.85))
                .frame(width: 5, height: 36)
                .offset(y: 28)
            leaf(size: 22, angle: -38, x: -12, y: 18)
            leaf(size: 22, angle: 38, x: 12, y: 18)
        }
    }

    private var smallPlantView: some View {
        ZStack {
            stem(height: 58)
            leaf(size: 28, angle: -42, x: -16, y: 10)
            leaf(size: 28, angle: 42, x: 16, y: 10)
            leaf(size: 22, angle: -18, x: -8, y: -8)
            leaf(size: 22, angle: 18, x: 8, y: -8)
        }
    }

    private var matureView: some View {
        ZStack {
            stem(height: 78)
            leaf(size: 34, angle: -48, x: -22, y: 18)
            leaf(size: 34, angle: 48, x: 22, y: 18)
            leaf(size: 30, angle: -28, x: -16, y: -4)
            leaf(size: 30, angle: 28, x: 16, y: -4)
            leaf(size: 24, angle: -8, x: -6, y: -22)
            leaf(size: 24, angle: 8, x: 6, y: -22)
            Circle()
                .fill(accentTint.opacity(0.85))
                .frame(width: 16, height: 16)
                .offset(y: -38)
        }
    }

    private var bloomingView: some View {
        ZStack {
            stem(height: 86)
            leaf(size: 36, angle: -50, x: -24, y: 22)
            leaf(size: 36, angle: 50, x: 24, y: 22)
            leaf(size: 32, angle: -30, x: -18, y: 0)
            leaf(size: 32, angle: 30, x: 18, y: 0)
            // Flower / fruit cluster
            ZStack {
                ForEach(0..<6, id: \.self) { i in
                    Capsule()
                        .fill(accentTint.opacity(thirsty ? 0.55 : 0.9))
                        .frame(width: 10, height: 22)
                        .offset(y: -16)
                        .rotationEffect(.degrees(Double(i) * 60))
                }
                Circle()
                    .fill(fruitReady ? Color.orange : Color(red: 0.95, green: 0.82, blue: 0.25))
                    .frame(width: 18, height: 18)
                if fruitReady {
                    Circle()
                        .fill(Color.orange)
                        .frame(width: 10, height: 10)
                        .offset(x: 16, y: 8)
                    Circle()
                        .fill(Color.orange.opacity(0.9))
                        .frame(width: 9, height: 9)
                        .offset(x: -14, y: 10)
                }
            }
            .offset(y: -44)
        }
    }

    private func stem(height: CGFloat) -> some View {
        Capsule()
            .fill(
                LinearGradient(
                    colors: [leafTint.opacity(0.95), Color(red: 0.18, green: 0.42, blue: 0.28)],
                    startPoint: .top,
                    endPoint: .bottom
                )
            )
            .frame(width: 7, height: height)
            .offset(y: 58 - height / 2)
    }

    private func leaf(size: CGFloat, angle: Double, x: CGFloat, y: CGFloat) -> some View {
        Capsule()
            .fill(
                LinearGradient(
                    colors: [leafTint, leafTint.opacity(0.65)],
                    startPoint: .top,
                    endPoint: .bottom
                )
            )
            .frame(width: size * 0.42, height: size)
            .overlay(
                Capsule()
                    .strokeBorder(Color.white.opacity(0.18), lineWidth: 0.8)
            )
            .rotationEffect(.degrees(angle))
            .offset(x: x, y: y)
            .shadow(color: leafTint.opacity(0.35), radius: 4, y: 2)
    }
}
