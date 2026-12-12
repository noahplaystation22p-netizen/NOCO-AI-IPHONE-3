import SwiftUI

/// Premium presentation shell: progress, back, skip, Weiter/Fertig.
struct OnboardingChrome<Content: View>: View {
    let pageCount: Int
    @Binding var page: Int
    var finishTitle: String = "Fertig"
    var onClose: () -> Void
    var onFinished: (() -> Void)? = nil
    @ViewBuilder var content: (Int) -> Content

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            LiquidGlassBackground()

            VStack(spacing: 0) {
                HStack {
                    if page > 0 {
                        Button {
                            PaymentHaptics.soft()
                            withAnimation(motion) { page -= 1 }
                        } label: {
                            Image(systemName: "chevron.left")
                                .font(.system(size: 14, weight: .bold))
                                .foregroundStyle(.white.opacity(0.9))
                                .frame(width: 36, height: 36)
                                .background(.ultraThinMaterial, in: Circle())
                        }
                        .buttonStyle(.plain)
                    }
                    Spacer()
                    Button {
                        PaymentHaptics.soft()
                        onClose()
                    } label: {
                        Text("Überspringen")
                            .font(.system(size: 14, weight: .semibold, design: .rounded))
                            .foregroundStyle(TimepayTheme.textSecondary)
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 20)
                .padding(.top, 12)

                // Progress
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule().fill(Color.white.opacity(0.12))
                        Capsule()
                            .fill(TimepayTheme.accentGradient)
                            .frame(width: geo.size.width * CGFloat(page + 1) / CGFloat(max(1, pageCount)))
                    }
                }
                .frame(height: 4)
                .padding(.horizontal, 22)
                .padding(.top, 10)

                Text("\(page + 1) / \(pageCount)")
                    .font(.system(size: 11, weight: .bold, design: .rounded))
                    .foregroundStyle(TimepayTheme.textSecondary)
                    .padding(.top, 6)

                TabView(selection: $page) {
                    ForEach(0..<pageCount, id: \.self) { index in
                        content(index)
                            .tag(index)
                            .padding(.horizontal, 22)
                    }
                }
                .tabViewStyle(.page(indexDisplayMode: .never))
                .animation(motion, value: page)

                Button {
                    PaymentHaptics.medium()
                    if page < pageCount - 1 {
                        withAnimation(motion) { page += 1 }
                    } else {
                        onFinished?()
                        onClose()
                    }
                } label: {
                    Text(page < pageCount - 1 ? "Weiter" : finishTitle)
                        .font(.system(size: 17, weight: .bold, design: .rounded))
                        .foregroundStyle(.black)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .background {
                            Capsule()
                                .fill(.ultraThinMaterial)
                                .overlay(Capsule().fill(Color.white.opacity(0.92)))
                        }
                }
                .buttonStyle(GlassPrimaryButtonStyle())
                .padding(.horizontal, 22)
                .padding(.top, 12)
                .padding(.bottom, 28)
            }
        }
        .preferredColorScheme(.dark)
        .onChange(of: page) { _, _ in PaymentHaptics.soft() }
    }

    private var motion: Animation {
        reduceMotion ? .easeInOut(duration: 0.2) : .spring(response: 0.42, dampingFraction: 0.86)
    }
}

enum OnboardingProgress {
    private static let whatKey = "timepay.onboarding.what.done"
    private static let whyKey = "timepay.onboarding.why.done"
    private static let featuresKey = "timepay.onboarding.features.done"
    private static let earnKey = "timepay.onboarding.earn.done"
    private static let paySafetyKey = "timepay.onboarding.paysafety.done"

    static var whatDone: Bool {
        get { UserDefaults.standard.bool(forKey: whatKey) }
        set { UserDefaults.standard.set(newValue, forKey: whatKey) }
    }
    static var whyDone: Bool {
        get { UserDefaults.standard.bool(forKey: whyKey) }
        set { UserDefaults.standard.set(newValue, forKey: whyKey) }
    }
    static var featuresDone: Bool {
        get { UserDefaults.standard.bool(forKey: featuresKey) }
        set { UserDefaults.standard.set(newValue, forKey: featuresKey) }
    }
    static var earnDone: Bool {
        get { UserDefaults.standard.bool(forKey: earnKey) }
        set { UserDefaults.standard.set(newValue, forKey: earnKey) }
    }
    static var paySafetyDone: Bool {
        get { UserDefaults.standard.bool(forKey: paySafetyKey) }
        set { UserDefaults.standard.set(newValue, forKey: paySafetyKey) }
    }
}
