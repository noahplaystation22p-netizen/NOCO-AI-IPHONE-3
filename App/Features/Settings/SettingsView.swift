import SwiftUI
import SwiftData

struct SettingsView: View {
    @Environment(\.modelContext) private var modelContext
    @State private var dailyLimit = 180
    @State private var defaultPay = 1
    @State private var soundEnabled = true
    @State private var unlockShortcut = ""
    @State private var debounce = 10
    @State private var toast = ""
    @State private var toastVisible = false

    private var resolvedName: String {
        PaymentService.resolveShortcutName(from: unlockShortcut)
    }

    private var unlockConfigured: Bool {
        !resolvedName.isEmpty
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 22) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Konto")
                        .font(.system(size: 32, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                    Text("Zahlung, Unlock & Sicherheit")
                        .font(.system(size: 15, weight: .medium, design: .rounded))
                        .foregroundStyle(TimepayTheme.textSecondary)
                }
                .padding(.top, 8)

                // ——— How to wire NFC + Jomo ———
                settingsCard {
                    sectionLabel("So verknüpfst du alles")
                    tipRow(icon: "1.circle.fill", text: "In Kurzbefehle deinen Jomo-Kurzbefehl öffnen (z. B. „1 Minute“ Unlock).")
                    tipRow(icon: "2.circle.fill", text: "Oben den genauen Namen kopieren und hier einfügen.")
                    tipRow(icon: "3.circle.fill", text: "NFC-Automation: nur „TIMEPAY: 1 Minute bezahlen“ — nicht den Jomo-Befehl direkt.")
                    tipRow(icon: "4.circle.fill", text: "Nach Face ID: Unlock-Kurzbefehl → sofort zurück zu TIMEPAY + Live-Activity-Countdown.")
                }

                settingsCard {
                    sectionLabel("Dein Jomo- / Unlock-Kurzbefehl")

                    HStack(spacing: 10) {
                        Circle()
                            .fill(unlockConfigured ? TimepayTheme.success : TimepayTheme.danger.opacity(0.85))
                            .frame(width: 8, height: 8)
                        Text(unlockConfigured ? "Verknüpft: \(resolvedName)" : "Noch nicht verknüpft")
                            .font(.system(size: 13, weight: .semibold, design: .rounded))
                            .foregroundStyle(unlockConfigured ? TimepayTheme.success : TimepayTheme.danger)
                    }

                    HStack(spacing: 12) {
                        Image(systemName: "link")
                            .foregroundStyle(TimepayTheme.accentCyan)
                            .frame(width: 28)
                        TextField("Name oder shortcuts://…?name=", text: $unlockShortcut)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .foregroundStyle(.white)
                            .onChange(of: unlockShortcut) { _, _ in
                                autosave()
                            }
                    }
                    .padding(.vertical, 4)

                    Text("„TIMEPAY-Unlock“ existiert nicht von alleine — nimm den echten Namen aus der Kurzbefehle-App (dein Jomo 1‑Minuten-Befehl).")
                        .font(.system(size: 12, weight: .regular, design: .rounded))
                        .foregroundStyle(TimepayTheme.textSecondary)

                    HStack(spacing: 10) {
                        Button {
                            PaymentService.shared.openShortcutsApp()
                        } label: {
                            Text("Kurzbefehle öffnen")
                                .font(.system(size: 14, weight: .semibold, design: .rounded))
                                .foregroundStyle(.white)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 12)
                                .background(Color.white.opacity(0.08), in: Capsule())
                        }
                        .buttonStyle(.plain)

                        Button {
                            save()
                            if resolvedName.isEmpty {
                                flash("Zuerst Namen einfügen")
                            } else {
                                PaymentService.shared.openUnlockShortcut(named: resolvedName)
                                flash("Starte „\(resolvedName)“")
                            }
                        } label: {
                            Text("Testen")
                                .font(.system(size: 14, weight: .semibold, design: .rounded))
                                .foregroundStyle(TimepayTheme.accentCyan)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 12)
                                .background(Color.white.opacity(0.06), in: Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                }

                settingsCard {
                    sectionLabel("Limits")
                    modernStepper(
                        title: "Tageslimit",
                        value: "\(dailyLimit) Min",
                        onMinus: { dailyLimit = max(10, dailyLimit - 10) },
                        onPlus: { dailyLimit = min(600, dailyLimit + 10) }
                    )
                    Text("In 10‑Minuten-Schritten.")
                        .font(.system(size: 12, weight: .regular, design: .rounded))
                        .foregroundStyle(TimepayTheme.textSecondary)
                    Divider().overlay(Color.white.opacity(0.08))
                    modernStepper(
                        title: "Standard-Zahlung",
                        value: "\(defaultPay) Min",
                        onMinus: { defaultPay = max(1, defaultPay - 1) },
                        onPlus: { defaultPay = min(120, defaultPay + 1) }
                    )
                }

                settingsCard {
                    sectionLabel("Sicherheit")
                    modernStepper(
                        title: "Doppel-Scan-Schutz",
                        value: "\(debounce) s",
                        onMinus: { debounce = max(1, debounce - 1) },
                        onPlus: { debounce = min(30, debounce + 1) }
                    )
                    Text("Debounce = Wartezeit, damit derselbe NFC-Scan nicht zweimal abbucht. Niedriger = schneller hintereinander zahlen.")
                        .font(.system(size: 12, weight: .regular, design: .rounded))
                        .foregroundStyle(TimepayTheme.textSecondary)
                    Divider().overlay(Color.white.opacity(0.08))
                    Toggle(isOn: $soundEnabled) {
                        HStack(spacing: 12) {
                            Image(systemName: "speaker.wave.2.fill")
                                .foregroundStyle(TimepayTheme.accentCyan)
                                .frame(width: 28)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Zahlungssound")
                                    .foregroundStyle(.white)
                                Text(BiometricAuth.biometryLabel)
                                    .font(.system(size: 12, weight: .regular, design: .rounded))
                                    .foregroundStyle(TimepayTheme.textSecondary)
                            }
                        }
                    }
                    .tint(TimepayTheme.accentCyan)
                }

                Button {
                    save()
                    flash(unlockConfigured ? "Gespeichert" : "Gespeichert — Unlock noch leer")
                } label: {
                    Text("Speichern")
                        .font(.system(size: 17, weight: .bold, design: .rounded))
                        .foregroundStyle(.black)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .background(Color.white, in: Capsule())
                }
                .buttonStyle(GlassPrimaryButtonStyle())

                if toastVisible {
                    Text(toast)
                        .font(.system(size: 13, weight: .semibold, design: .rounded))
                        .foregroundStyle(TimepayTheme.success)
                        .frame(maxWidth: .infinity)
                }
            }
            .padding(.horizontal, 22)
            .padding(.bottom, 28)
        }
        .onAppear(perform: load)
        .onChange(of: soundEnabled) { _, _ in autosave() }
        .onChange(of: dailyLimit) { _, _ in autosave() }
        .onChange(of: defaultPay) { _, _ in autosave() }
        .onChange(of: debounce) { _, _ in autosave() }
    }

    private func settingsCard<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            content()
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            ZStack {
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .fill(.ultraThinMaterial)
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [Color.white.opacity(0.14), Color.white.opacity(0.03), TimepayTheme.accentBlue.opacity(0.08)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .strokeBorder(TimepayTheme.glassStrokeGradient, lineWidth: 1.1)
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [Color.white.opacity(0.16), .clear],
                            startPoint: .top,
                            endPoint: .center
                        )
                    )
                    .blendMode(.plusLighter)
                    .opacity(0.45)
            }
            .shadow(color: .black.opacity(0.28), radius: 18, y: 10)
        }
    }

    private func sectionLabel(_ title: String) -> some View {
        Text(title.uppercased())
            .font(.system(size: 11, weight: .bold, design: .rounded))
            .tracking(1.2)
            .foregroundStyle(TimepayTheme.textSecondary)
    }

    private func modernStepper(title: String, value: String, onMinus: @escaping () -> Void, onPlus: @escaping () -> Void) -> some View {
        HStack {
            Text(title)
                .font(.system(size: 16, weight: .medium, design: .rounded))
                .foregroundStyle(.white)
            Spacer()
            HStack(spacing: 14) {
                circleButton("minus", action: onMinus)
                Text(value)
                    .font(.system(size: 15, weight: .semibold, design: .rounded))
                    .foregroundStyle(.white)
                    .frame(minWidth: 64)
                circleButton("plus", action: onPlus)
            }
        }
    }

    private func circleButton(_ system: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: system)
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(.white)
                .frame(width: 32, height: 32)
                .background(Color.white.opacity(0.1), in: Circle())
        }
        .buttonStyle(.plain)
    }

    private func tipRow(icon: String, text: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(TimepayTheme.accentCyan)
                .frame(width: 22)
            Text(text)
                .font(.system(size: 14, weight: .medium, design: .rounded))
                .foregroundStyle(TimepayTheme.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func load() {
        let s = PaymentService.shared.settings(in: modelContext)
        dailyLimit = s.dailyLimitMinutes
        defaultPay = s.defaultPayMinutes
        soundEnabled = s.soundEnabled
        unlockShortcut = s.unlockShortcutName == "TIMEPAY-Unlock" ? "" : s.unlockShortcutName
        debounce = s.debounceSeconds
    }

    private func save() {
        let s = PaymentService.shared.settings(in: modelContext)
        s.dailyLimitMinutes = dailyLimit
        s.defaultPayMinutes = defaultPay
        s.soundEnabled = soundEnabled
        s.unlockShortcutName = resolvedName
        s.debounceSeconds = debounce
        try? modelContext.save()
        unlockShortcut = resolvedName
    }

    private func autosave() {
        save()
    }

    private func flash(_ message: String) {
        toast = message
        withAnimation(.easeOut(duration: 0.2)) { toastVisible = true }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.8) {
            withAnimation(.easeIn(duration: 0.25)) { toastVisible = false }
        }
    }
}
