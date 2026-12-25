import SwiftUI

struct LoadFailedView: View {
    @Environment(LedgerStore.self) private var store
    let error: LedgerError
    @State private var isPickingBackup = false
    @State private var isConfirmingPrevious = false

    var body: some View {
        ContentUnavailableView {
            Label("Could not open your data", systemImage: "exclamationmark.triangle")
        } description: {
            Text(explanation)
        } actions: {
            Button("Try again") {
                Task { await store.load() }
            }
            .buttonStyle(.borderedProminent)
            if error == .unreadable {
                Button("Use the previous copy") { isConfirmingPrevious = true }
            }
            if error == .unreadable || error == .noPreviousCopy {
                Button("Restore a backup") { isPickingBackup = true }
            }
        }
        .confirmationDialog("Use the previous copy?", isPresented: $isConfirmingPrevious, titleVisibility: .visible) {
            Button("Use the previous copy") {
                Task { await store.recoverPrevious() }
            }
        } message: {
            Text("This copy is from the last time that you opened the app and saved. Later expenses can be missing. The damaged file is kept.")
        }
        .restoresBackup(isPicking: $isPickingBackup) {}
    }

    private var explanation: LocalizedStringKey {
        switch error {
        case .newerVersion: "A newer version of Honey Money saved this data. Update the app."
        case .unavailable: "The file was not changed. Unlock your iPhone and try again."
        case .noPreviousCopy: "There is no previous copy that the app can read. Restore a backup."
        case .unreadable, .notSaved: "The file is damaged. It was not changed."
        }
    }
}

#Preview {
    LoadFailedView(error: .unreadable)
        .environment(LedgerStore.preview)
}
