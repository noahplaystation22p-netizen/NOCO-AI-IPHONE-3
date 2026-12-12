import SwiftUI
import SwiftData

/// Only escape hatch for Aufstocken lock before unlock date.
struct FactoryResetSheet: View {
    var onDone: (Bool) -> Void

    @Environment(\.modelContext) private var modelContext
    @State private var typed = ""
    @State private var errorText: String?

    var body: some View {
        NavigationStack {
            ZStack {
                LiquidGlassBackground()
                VStack(alignment: .leading, spacing: 18) {
                    Text("App zurücksetzen")
                        .font(.system(size: 28, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)

                    Text("Hebt die Aufstocken-Sperre auf. Guthaben und Buchungen bleiben. Tippe RESET und bestätige mit Face ID.")
                        .font(.system(size: 14, weight: .medium, design: .rounded))
                        .foregroundStyle(TimepayTheme.textSecondary)

                    TextField("RESET", text: $typed)
                        .textInputAutocapitalization(.characters)
                        .autocorrectionDisabled()
                        .padding(14)
                        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                        .foregroundStyle(.white)

                    if let errorText {
                        Text(errorText)
                            .foregroundStyle(TimepayTheme.danger)
                            .font(.system(size: 13, weight: .semibold, design: .rounded))
                    }

                    Button {
                        Task { await reset() }
                    } label: {
                        Text("Mit Face ID zurücksetzen")
                            .font(.system(size: 17, weight: .bold, design: .rounded))
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 16)
                            .background(TimepayTheme.danger.opacity(0.9), in: Capsule())
                    }
                    .buttonStyle(GlassPrimaryButtonStyle())
                    .disabled(typed.trimmingCharacters(in: .whitespaces) != "RESET")
                    .opacity(typed.trimmingCharacters(in: .whitespaces) == "RESET" ? 1 : 0.45)

                    Button("Abbrechen") { onDone(false) }
                        .foregroundStyle(TimepayTheme.textSecondary)
                        .frame(maxWidth: .infinity)

                    Spacer()
                }
                .padding(22)
            }
            .toolbar(.hidden, for: .navigationBar)
        }
        .preferredColorScheme(.dark)
    }

    @MainActor
    private func reset() async {
        guard typed.trimmingCharacters(in: .whitespaces) == "RESET" else { return }
        let ok = await BiometricAuth.authorizePayment()
        guard ok else {
            errorText = "Face ID abgebrochen"
            PaymentHaptics.error()
            return
        }
        PaymentService.shared.factoryClearTopUpLock(in: modelContext)
        PaymentHaptics.success()
        onDone(true)
    }
}
