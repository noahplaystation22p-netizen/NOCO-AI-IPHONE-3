import SwiftUI

/// Lightweight skin preview for the card shop — no TimelineView, CoreMotion, or count animation.
struct ShopCardPreview: View {
    let balance: Int
    let cardNumber: String
    let skinId: String
    var frosted: Bool = false

    private let cardAspect: CGFloat = 1.84
    private var skin: CardSkin { CardCatalog.skin(id: skinId) }

    private var primaryText: Color {
        skin.metallic && skin.id == "platinum" ? Color(red: 0.12, green: 0.14, blue: 0.2) : .white
    }

    private var last4: String {
        let digits = cardNumber.filter(\.isNumber)
        return String(digits.suffix(4))
    }

    private var formattedNumber: String {
        let digits = cardNumber.filter(\.isNumber)
        guard digits.count >= 16 else {
            return cardNumber.isEmpty ? "••••  ••••  ••••  ••••" : cardNumber
        }
        let chunks = stride(from: 0, to: 16, by: 4).map { i -> String in
            let start = digits.index(digits.startIndex, offsetBy: i)
            let end = digits.index(start, offsetBy: 4)
            return String(digits[start..<end])
        }
        return chunks.joined(separator: "  ")
    }

    var body: some View {
        GeometryReader { geo in
            let width = geo.size.width
            let height = width / cardAspect
            ZStack {
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: skin.gradient,
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )

                if skin.metallic {
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [Color.white.opacity(0.22), .clear, Color.white.opacity(0.08)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .blendMode(.overlay)
                }

                // Static shine highlight (no TimelineView).
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(
                        LinearGradient(
                            stops: [
                                .init(color: .clear, location: 0.05),
                                .init(color: Color.white.opacity(0.18), location: 0.18),
                                .init(color: .clear, location: 0.32)
                            ],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .blendMode(.screen)

                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("TIMEPAY")
                                .font(.system(size: 11, weight: .bold, design: .rounded))
                                .tracking(1.8)
                                .foregroundStyle(primaryText.opacity(0.78))
                            Text(skin.name.uppercased())
                                .font(.system(size: 9, weight: .semibold, design: .rounded))
                                .tracking(1.0)
                                .foregroundStyle(skin.accent.opacity(0.9))
                        }
                        Spacer()
                        Image(systemName: "wave.3.right")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(skin.accent)
                    }

                    Spacer(minLength: 2)

                    Text(formattedNumber)
                        .font(.system(size: 12, weight: .semibold, design: .rounded).monospacedDigit())
                        .foregroundStyle(primaryText.opacity(0.9))
                        .tracking(1.6)
                        .minimumScaleFactor(0.7)
                        .lineLimit(1)

                    HStack(alignment: .bottom) {
                        VStack(alignment: .leading, spacing: 1) {
                            Text("GUTHABEN")
                                .font(.system(size: 8, weight: .bold, design: .rounded))
                                .foregroundStyle(primaryText.opacity(0.5))
                            HStack(alignment: .firstTextBaseline, spacing: 4) {
                                Text("\(balance)")
                                    .font(.system(size: 26, weight: .bold, design: .rounded))
                                    .foregroundStyle(primaryText)
                                Text("MIN")
                                    .font(.system(size: 10, weight: .bold, design: .rounded))
                                    .foregroundStyle(skin.accent)
                                    .padding(.bottom, 3)
                            }
                        }
                        Spacer()
                        Text("•• \(last4)")
                            .font(.system(size: 10, weight: .semibold, design: .rounded).monospacedDigit())
                            .foregroundStyle(primaryText.opacity(0.55))
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 14)

                if frosted {
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [
                                    Color.white.opacity(0.28),
                                    Color.cyan.opacity(0.08),
                                    Color.clear
                                ],
                                startPoint: .top,
                                endPoint: .center
                            )
                        )
                        .blendMode(.screen)
                        .allowsHitTesting(false)
                }

                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .strokeBorder(
                        LinearGradient(
                            colors: frosted
                                ? [Color.white.opacity(0.7), Color.cyan.opacity(0.25), Color.white.opacity(0.2)]
                                : [Color.white.opacity(0.5), Color.white.opacity(0.12), skin.accent.opacity(0.4)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 1.1
                    )
            }
            .frame(width: width, height: height)
            .shadow(color: Color.black.opacity(0.28), radius: 10, y: 6)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
        }
        .aspectRatio(cardAspect, contentMode: .fit)
        .frame(maxHeight: 140)
        .frame(maxWidth: .infinity)
        .allowsHitTesting(false)
    }
}
