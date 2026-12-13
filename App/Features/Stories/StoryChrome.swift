import SwiftUI

/// Shared full-screen story shell: glass background, skip/back, progress, Weiter/Fertig.
struct StoryChrome<Content: View>: View {
    let pageCount: Int
    @Binding var page: Int
    var finishTitle: String = "Fertig"
    var onClose: () -> Void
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
                                .overlay(Circle().strokeBorder(Color.white.opacity(0.18), lineWidth: 1))
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Zurück")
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

                TabView(selection: $page) {
                    ForEach(0..<pageCount, id: \.self) { index in
                        content(index)
                            .tag(index)
                            .padding(.horizontal, 22)
                    }
                }
                .tabViewStyle(.page(indexDisplayMode: .never))
                .animation(motion, value: page)

                pageDots
                    .padding(.top, 8)

                Button {
                    PaymentHaptics.medium()
                    if page < pageCount - 1 {
                        withAnimation(motion) { page += 1 }
                    } else {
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
                .padding(.top, 14)
                .padding(.bottom, 28)
            }
        }
        .preferredColorScheme(.dark)
        .onChange(of: page) { _, _ in
            PaymentHaptics.soft()
        }
    }

    private var motion: Animation {
        reduceMotion ? .easeInOut(duration: 0.2) : .spring(response: 0.42, dampingFraction: 0.86)
    }

    private var pageDots: some View {
        HStack(spacing: 8) {
            ForEach(0..<pageCount, id: \.self) { i in
                Capsule()
                    .fill(i == page ? TimepayTheme.accentCyan : Color.white.opacity(0.25))
                    .frame(width: i == page ? 22 : 7, height: 7)
                    .animation(.spring(response: 0.35, dampingFraction: 0.8), value: page)
            }
        }
        .accessibilityHidden(true)
    }
}

struct StoryHeadline: View {
    let title: String
    let subtitle: String
    @State private var show = false

    var body: some View {
        VStack(spacing: 10) {
            Text(title)
                .font(.system(size: 28, weight: .bold, design: .rounded))
                .foregroundStyle(.white)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            Text(subtitle)
                .font(.system(size: 15, weight: .medium, design: .rounded))
                .foregroundStyle(TimepayTheme.textSecondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .opacity(show ? 1 : 0)
        .offset(y: show ? 0 : 10)
        .onAppear {
            show = false
            withAnimation(.spring(response: 0.45, dampingFraction: 0.86).delay(0.08)) {
                show = true
            }
        }
    }
}

struct StoryStage<Content: View>: View {
    var height: CGFloat = 280
    @ViewBuilder var content: Content

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .fill(.ultraThinMaterial)
                .overlay {
                    RoundedRectangle(cornerRadius: 28, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [
                                    Color.white.opacity(0.12),
                                    Color.white.opacity(0.02),
                                    TimepayTheme.accentBlue.opacity(0.14)
                                ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                }
                .overlay {
                    RoundedRectangle(cornerRadius: 28, style: .continuous)
                        .strokeBorder(TimepayTheme.glassStrokeGradient, lineWidth: 1.15)
                }
                .shadow(color: TimepayTheme.accentBlue.opacity(0.22), radius: 26, y: 12)

            content
                .padding(14)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
                .clipped()
        }
        .frame(maxWidth: .infinity)
        .frame(height: height)
        .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
    }
}

/// Floating phone silhouette with gentle 3D drift.
struct StoryPhone3D: View {
    var accent: Color = TimepayTheme.accentCyan
    @State private var tilt = false

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .fill(Color.black.opacity(0.45))
                .frame(width: 118, height: 220)
                .offset(y: 10)
                .blur(radius: 14)

            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [
                            Color(red: 0.12, green: 0.16, blue: 0.28),
                            Color(red: 0.04, green: 0.06, blue: 0.12)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .frame(width: 118, height: 220)
                .overlay {
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .fill(Color.black.opacity(0.55))
                        .padding(10)
                        .overlay {
                            VStack(spacing: 10) {
                                Capsule()
                                    .fill(Color.white.opacity(0.15))
                                    .frame(width: 36, height: 5)
                                    .padding(.top, 18)
                                Spacer()
                                Image(systemName: "wave.3.right")
                                    .font(.system(size: 28, weight: .semibold))
                                    .foregroundStyle(accent)
                                    .symbolEffect(.pulse, isActive: true)
                                Spacer()
                                Text("TIMEPAY")
                                    .font(.system(size: 10, weight: .bold, design: .rounded))
                                    .tracking(1.5)
                                    .foregroundStyle(.white.opacity(0.55))
                                    .padding(.bottom, 22)
                            }
                        }
                }
                .overlay {
                    RoundedRectangle(cornerRadius: 28, style: .continuous)
                        .strokeBorder(TimepayTheme.glassStrokeGradient, lineWidth: 1.2)
                }
                .rotation3DEffect(.degrees(tilt ? 12 : -10), axis: (x: 0.2, y: 1, z: 0.05), perspective: 0.65)
                .rotation3DEffect(.degrees(tilt ? -6 : 8), axis: (x: 1, y: 0, z: 0), perspective: 0.7)
        }
        .onAppear {
            withAnimation(.easeInOut(duration: 2.4).repeatForever(autoreverses: true)) {
                tilt = true
            }
        }
    }
}

struct StoryCardReader3D: View {
    @State private var near = false
    @State private var pulse = false

    var body: some View {
        ZStack {
            // Reader base
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [Color(white: 0.22), Color(white: 0.1)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .frame(width: 160, height: 70)
                .overlay {
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.2), lineWidth: 1)
                }
                .overlay {
                    HStack(spacing: 8) {
                        Circle()
                            .fill(pulse ? TimepayTheme.success : TimepayTheme.accentCyan)
                            .frame(width: 10, height: 10)
                            .shadow(color: (pulse ? TimepayTheme.success : TimepayTheme.accentCyan).opacity(0.8), radius: 6)
                        Text("NFC READER")
                            .font(.system(size: 11, weight: .bold, design: .rounded))
                            .tracking(1)
                            .foregroundStyle(.white.opacity(0.7))
                    }
                }
                .offset(y: 70)

            // Ripples
            ForEach(0..<3, id: \.self) { i in
                Circle()
                    .strokeBorder(TimepayTheme.accentCyan.opacity(pulse ? 0.05 : 0.35 - Double(i) * 0.1), lineWidth: 2)
                    .frame(width: 90 + CGFloat(i) * 36, height: 90 + CGFloat(i) * 36)
                    .scaleEffect(pulse ? 1.25 : 0.85)
                    .offset(y: -10)
            }

            StoryPhone3D(accent: TimepayTheme.accentCyan)
                .scaleEffect(0.72)
                .offset(y: near ? 18 : -36)
                .rotation3DEffect(.degrees(near ? 18 : -8), axis: (x: 1, y: 0.15, z: 0), perspective: 0.6)
        }
        .onAppear {
            withAnimation(.easeInOut(duration: 1.6).repeatForever(autoreverses: true)) {
                near = true
                pulse = true
            }
        }
    }
}
