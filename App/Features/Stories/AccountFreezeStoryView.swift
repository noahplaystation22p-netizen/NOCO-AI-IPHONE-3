import SwiftUI

/// Three animated beats explaining why freezing the account helps focus.
struct AccountFreezeStoryView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var page = 0
    @State private var pulse = false

    var body: some View {
        StoryChrome(pageCount: 3, page: $page, onClose: { dismiss() }) { index in
            switch index {
            case 0: pageDistraction
            case 1: pageFreeze
            default: pageFocus
            }
        }
        .onChange(of: page) { _, _ in
            pulse = false
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
                withAnimation(.easeInOut(duration: 1.6).repeatForever(autoreverses: true)) {
                    pulse = true
                }
            }
        }
        .onAppear {
            withAnimation(.easeInOut(duration: 1.6).repeatForever(autoreverses: true)) {
                pulse = true
            }
        }
    }

    private var pageDistraction: some View {
        VStack(spacing: 28) {
            Spacer()
            ZStack {
                ForEach(0..<3, id: \.self) { i in
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .fill(Color.white.opacity(0.08))
                        .frame(width: 160, height: 70)
                        .overlay {
                            HStack {
                                Image(systemName: ["message.fill", "play.rectangle.fill", "bell.fill"][i])
                                    .foregroundStyle(TimepayTheme.danger.opacity(0.9))
                                Text(["Ping", "Reel", "Alert"][i])
                                    .font(.system(size: 14, weight: .semibold, design: .rounded))
                                    .foregroundStyle(.white)
                            }
                        }
                        .offset(x: CGFloat(i - 1) * 18, y: CGFloat(i) * 16 + (pulse ? -6 : 6))
                        .rotationEffect(.degrees(Double(i - 1) * 4))
                }
            }
            .frame(height: 180)

            Text("Ablenkung gewinnt")
                .font(.system(size: 28, weight: .bold, design: .rounded))
                .foregroundStyle(.white)
            Text("Ein Blick aufs Handy — und Lernen, Gespräche oder Fokus sind weg.")
                .font(.system(size: 15, weight: .medium, design: .rounded))
                .foregroundStyle(TimepayTheme.textSecondary)
                .multilineTextAlignment(.center)
            Spacer()
        }
    }

    private var pageFreeze: some View {
        VStack(spacing: 28) {
            Spacer()
            ZStack {
                Circle()
                    .stroke(TimepayTheme.accentCyan.opacity(0.25), lineWidth: 2)
                    .frame(width: pulse ? 180 : 140, height: pulse ? 180 : 140)
                Image(systemName: "snowflake")
                    .font(.system(size: 64, weight: .semibold))
                    .foregroundStyle(TimepayTheme.accentCyan)
                    .scaleEffect(pulse ? 1.06 : 0.94)
                    .rotationEffect(.degrees(pulse ? 12 : -8))
            }
            .frame(height: 200)

            Text("Einfrieren stoppt Pay")
                .font(.system(size: 28, weight: .bold, design: .rounded))
                .foregroundStyle(.white)
            Text("Du wählst Grund und Dauer. Danach: kein Unlock, keine Auszahlung — und du kannst es nicht abbrechen.")
                .font(.system(size: 15, weight: .medium, design: .rounded))
                .foregroundStyle(TimepayTheme.textSecondary)
                .multilineTextAlignment(.center)
            Spacer()
        }
    }

    private var pageFocus: some View {
        VStack(spacing: 28) {
            Spacer()
            VStack(spacing: 10) {
                Text("01:00:00")
                    .font(.system(size: 44, weight: .bold, design: .rounded).monospacedDigit())
                    .foregroundStyle(.white)
                    .opacity(pulse ? 1 : 0.7)
                Text("Konto eingefroren · Lernen")
                    .font(.system(size: 14, weight: .semibold, design: .rounded))
                    .foregroundStyle(TimepayTheme.accentCyan)
            }
            .padding(28)
            .frame(maxWidth: .infinity)
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 28, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 28, style: .continuous)
                    .strokeBorder(TimepayTheme.accentCyan.opacity(0.35), lineWidth: 1)
            )
            .padding(.horizontal, 8)

            Text("Raum für das, was zählt")
                .font(.system(size: 28, weight: .bold, design: .rounded))
                .foregroundStyle(.white)
            Text("Live Activity erinnert dich (bis 4 Std.). Nach erfolgreichem Abschluss: Freeze Bonus = 5 % der Zeit (abgerundet), nur wenn daraus mindestens 1 Minute wird — maximal 10.")
                .font(.system(size: 15, weight: .medium, design: .rounded))
                .foregroundStyle(TimepayTheme.textSecondary)
                .multilineTextAlignment(.center)
            Spacer()
        }
    }
}
