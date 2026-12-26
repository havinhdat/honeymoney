import SwiftUI
import UniformTypeIdentifiers

private struct BackupRestorer: ViewModifier {
    @Binding var isPicking: Bool
    let onRestored: () -> Void

    @Environment(LedgerStore.self) private var store
    @State private var backup: Ledger?
    @State private var problem: String?

    func body(content: Content) -> some View {
        content
            .fileImporter(isPresented: $isPicking, allowedContentTypes: [.json]) { picked in
                Task { await open(picked) }
            }
            .fileDialogDefaultDirectory(store.backup?.status.folder)
            .task { await store.backup?.refresh() }
            .confirmationDialog(
                title,
                isPresented: Binding(get: { backup != nil }, set: { if !$0 { backup = nil } }),
                titleVisibility: .visible,
                presenting: backup
            ) { backup in
                Button("Replace all data", role: .destructive) {
                    Task {
                        if await store.replaceAll(with: backup) { onRestored() }
                    }
                }
            } message: { backup in
                if isShared {
                    Text("The backup has \(backup.expenses.count) expenses. Changes after this backup are lost on both iPhones. Later expenses go to Recently deleted.")
                } else {
                    Text("The backup has \(backup.expenses.count) expenses. Data that is on this iPhone now is removed. You cannot undo this.")
                }
            }
            .alert(
                "Could not open the backup",
                isPresented: Binding(get: { problem != nil }, set: { if !$0 { problem = nil } }),
                presenting: problem
            ) { _ in
                Button("OK", role: .cancel) {}
            } message: { Text($0) }
    }

    private var isShared: Bool {
        store.sync?.isOn ?? false
    }

    private var title: LocalizedStringKey {
        isShared ? "Replace all data on both iPhones?" : "Replace all data on this iPhone?"
    }

    private func open(_ picked: Result<URL, any Error>) async {
        do {
            backup = try LedgerCoding.decode(try await ImportedFile.read(picked.get()))
        } catch LedgerError.newerVersion {
            problem = String(localized: "A newer version of Honey Money made this backup. Update the app.")
        } catch {
            problem = String(localized: "The app cannot read this file. Nothing was changed.")
        }
    }
}

extension View {
    func restoresBackup(isPicking: Binding<Bool>, onRestored: @escaping () -> Void) -> some View {
        modifier(BackupRestorer(isPicking: isPicking, onRestored: onRestored))
    }
}
