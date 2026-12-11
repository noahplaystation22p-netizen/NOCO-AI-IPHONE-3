import SwiftUI
import SwiftData

struct SettingsView: View {
    @Environment(\.modelContext) private var modelContext
    @State private var dailyLimit = 180
    @State private var defaultPay = 1
    @State private var soundEnabled = true
    @State private var unlockShortcut = "TIMEPAY-Unlock"
    @State private var debounce = 10
    @State private var toast = ""
    @State private var toastVisible = false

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

                settingsCard {
                    sectionLabel("Unlock-Kurzbefehl")
                    HStack(spacing: 12) {
                        Image(systemName: "lock.open.fill")
                            .foregroundStyle(TimepayTheme.accentCyan)
                            .frame(width: 28)
                        TextField("Exakter Name", text: $unlockShortcut)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .foregroundStyle(.white)
                    }
                    .padding(.vertical, 4)

                    Text("Nach Face ID startet TIMEPAY diesen Kurzbefehl (z. B. Jomo Unlock). Name 1:1.")
                        .font(.system(size: 12, weight: .regular, design: .rounded))
                        .foregroundStyle(TimepayTheme.textSecondary)

                    Button {
                        PaymentService.shared.openUnlockShortcut(named: unlockShortcut)
                        flash("Kurzbefehl gestartet")
                    } label: {
                        Text("Testen")
                            .font(.system(size: 15, weight: .semibold, design: .rounded))
                            .foregroundStyle(TimepayTheme.accentCyan)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .background(Color.white.opacity(0.06), in: Capsule())
                    }
                    .buttonStyle(.plain)
                }

                settingsCard {
                    sectionLabel("Limits")
                    modernStepper(
                        title: "Tageslimit",
                        value: "\(dailyLimit) Min",
                        onMinus: { dailyLimit = max(30, dailyLimit - 15) },
                        onPlus: { dailyLimit = min(600, dailyLimit + 15) }
                    )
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
                        title: "Debounce",
                        value: "\(debounce) s",
                        onMinus: { debounce = max(3, debounce - 1) },
                        onPlus: { debounce = min(60, debounce + 1) }
                    )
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

                settingsCard {
                    sectionLabel("NFC-Flow")
                    tipRow(icon: "wave.3.right", text: "Automation → TIMEPAY „1 Minute bezahlen“")
                    tipRow(icon: "speaker.plus.fill", text: "Zweimal Lauter → Face ID → Unlock")
                    tipRow(icon: "speaker.minus.fill", text: "Zweimal Leiser → abbrechen")
                }

                Button {
                    save()
                    flash("Gespeichert")
                } label: {
                    Text("Speichern")
                        .font(.system(size: 17, weight: .bold, design: .rounded))
                        .foregroundStyle(.black)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .background(Color.white, in: Capsule())
                }
                .buttonStyle(GlassPrimaryButtonStyle())
                .padding(.top, 4)

                if toastVisible {
                    Text(toast)
                        .font(.system(size: 13, weight: .semibold, design: .rounded))
                        .foregroundStyle(TimepayTheme.success)
                        .frame(maxWidth: .infinity)
                        .transition(.opacity.combined(with: .move(edge: .bottom)))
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
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(.ultraThinMaterial)
                .overlay {
                    RoundedRectangle(cornerRadius: 24, style: .continuous)
                        .fill(Color.white.opacity(0.04))
                }
                .overlay {
                    RoundedRectangle(cornerRadius: 24, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.14), lineWidth: 1)
                }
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
        unlockShortcut = s.unlockShortcutName
        debounce = s.debounceSeconds
    }

    private func save() {
        let s = PaymentService.shared.settings(in: modelContext)
        s.dailyLimitMinutes = dailyLimit
        s.defaultPayMinutes = defaultPay
        s.soundEnabled = soundEnabled
        s.unlockShortcutName = unlockShortcut.trimmingCharacters(in: .whitespacesAndNewlines)
        s.debounceSeconds = debounce
        try? modelContext.save()
    }

    private func autosave() {
        save()
    }

    private func flash(_ message: String) {
        toast = message
        withAnimation(.easeOut(duration: 0.2)) { toastVisible = true }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.6) {
            withAnimation(.easeIn(duration: 0.25)) { toastVisible = false }
        }
    }
}
