import SwiftUI
import SwiftData
import UniformTypeIdentifiers

struct BackupFileDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.json] }
    var data: Data

    init(data: Data = Data()) {
        self.data = data
    }

    init(configuration: ReadConfiguration) throws {
        data = configuration.file.regularFileContents ?? Data()
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}

struct BackupSharePayload: Transferable {
    let data: Data

    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: .json) { (item: BackupSharePayload) in
            item.data
        }
        .suggestedFileName("TIMEPAY-Backup.json")
    }
}

struct BackupSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    @State private var message = ""
    @State private var summary = ""
    @State private var payload: BackupSharePayload?
    @State private var exportDocument = BackupFileDocument()
    @State private var showExporter = false
    @State private var showImporter = false
    @State private var pending: TimepayBackup?
    @State private var confirmRestore = false
    @State private var busy = false

    var body: some View {
        NavigationStack {
            ZStack {
                LiquidGlassBackground()
                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 18) {
                        Text("Sichert Guthaben, Karte, Einstellungen und die letzten Buchungen. Wiederherstellen setzt Guthaben und Einstellungen nach Face ID. Vorhandene Buchungen bleiben, fehlende werden ergänzt. Aktive Sperren bleiben.")
                            .font(.system(size: 14, weight: .medium, design: .rounded))
                            .foregroundStyle(TimepayTheme.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)

                        if !summary.isEmpty {
                            Text(summary)
                                .font(.system(size: 15, weight: .semibold, design: .rounded))
                                .foregroundStyle(.white)
                        }

                        if let payload {
                            ShareLink(
                                item: payload,
                                preview: SharePreview("TIMEPAY-Backup")
                            ) {
                                Text("Backup teilen")
                                    .font(.system(size: 17, weight: .bold, design: .rounded))
                                    .foregroundStyle(.black)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 16)
                                    .background(TimepayTheme.accentCyan, in: Capsule())
                            }
                            .buttonStyle(.plain)
                            .disabled(busy)
                        }

                        Button {
                            showExporter = true
                        } label: {
                            Text("In Dateien sichern")
                                .font(.system(size: 16, weight: .semibold, design: .rounded))
                                .foregroundStyle(.white)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 14)
                                .background(Color.white.opacity(0.1), in: Capsule())
                        }
                        .buttonStyle(.plain)
                        .disabled(payload == nil || busy)

                        Button {
                            showImporter = true
                        } label: {
                            Text("Backup wiederherstellen")
                                .font(.system(size: 16, weight: .bold, design: .rounded))
                                .foregroundStyle(.white)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 14)
                                .background(Color.white.opacity(0.14), in: Capsule())
                        }
                        .buttonStyle(.plain)
                        .disabled(busy)

                        if !message.isEmpty {
                            Text(message)
                                .font(.system(size: 13, weight: .semibold, design: .rounded))
                                .foregroundStyle(TimepayTheme.accentCyan)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .padding(22)
                }
            }
            .navigationTitle("Backup")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Fertig") { dismiss() }
                        .foregroundStyle(TimepayTheme.accentCyan)
                }
            }
            .preferredColorScheme(.dark)
        }
        .onAppear { reloadExport() }
        .fileExporter(
            isPresented: $showExporter,
            document: exportDocument,
            contentType: .json,
            defaultFilename: "TIMEPAY-Backup"
        ) { result in
            switch result {
            case .success:
                message = "Backup gesichert"
                PaymentHaptics.success()
            case .failure:
                message = "Export fehlgeschlagen"
                PaymentHaptics.error()
            }
        }
        .fileImporter(isPresented: $showImporter, allowedContentTypes: [.json], allowsMultipleSelection: false) { result in
            switch result {
            case .success(let urls):
                if let url = urls.first { importFile(url) }
            case .failure:
                message = "Import abgebrochen"
            }
        }
        .alert("Backup wiederherstellen?", isPresented: $confirmRestore) {
            Button("Abbrechen", role: .cancel) { pending = nil }
            Button("Wiederherstellen") {
                Task { await confirmRestoreNow() }
            }
        } message: {
            if let pending {
                Text("Guthaben \(pending.balanceMinutes) Min und Einstellungen werden übernommen. \(pending.transactions.count) Buchungen werden ergänzt, falls sie fehlen.")
            }
        }
    }

    private func reloadExport() {
        do {
            let data = try BackupService.exportData(in: modelContext)
            let backup = try BackupService.parse(data)
            payload = BackupSharePayload(data: data)
            exportDocument = BackupFileDocument(data: data)
            summary = BackupService.summarize(backup)
        } catch {
            payload = nil
            message = (error as? LocalizedError)?.errorDescription ?? "Export fehlgeschlagen"
        }
    }

    private func importFile(_ url: URL) {
        let accessed = url.startAccessingSecurityScopedResource()
        defer { if accessed { url.stopAccessingSecurityScopedResource() } }
        do {
            let data = try Data(contentsOf: url)
            pending = try BackupService.parse(data)
            confirmRestore = true
        } catch {
            pending = nil
            message = (error as? LocalizedError)?.errorDescription ?? "Backup ungültig"
            PaymentHaptics.error()
        }
    }

    @MainActor
    private func confirmRestoreNow() async {
        guard let pending else { return }
        busy = true
        defer { busy = false }
        let ok = await BiometricAuth.authorizeSensitive(reason: "TIMEPAY-Backup wiederherstellen")
        guard ok else {
            message = "\(BiometricAuth.biometryLabel) abgebrochen"
            PaymentHaptics.error()
            self.pending = nil
            return
        }
        do {
            let report = try BackupService.restore(pending, in: modelContext)
            message = report.message
            PaymentHaptics.success()
            self.pending = nil
            reloadExport()
        } catch {
            message = (error as? LocalizedError)?.errorDescription ?? "Wiederherstellen fehlgeschlagen"
            PaymentHaptics.error()
        }
    }
}
