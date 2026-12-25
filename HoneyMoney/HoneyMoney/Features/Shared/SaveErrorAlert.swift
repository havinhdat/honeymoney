import SwiftUI

private struct SaveErrorAlert: ViewModifier {
    let isSheet: Bool

    @Environment(LedgerStore.self) private var store

    private var isPresented: Binding<Bool> {
        Binding(
            get: { store.saveFailed && (isSheet || store.openSheets == 0) },
            set: { if !$0 { store.saveFailed = false } }
        )
    }

    func body(content: Content) -> some View {
        content
            .alert("Could not save", isPresented: isPresented) {
                Button("OK", role: .cancel) {}
            } message: {
                Text("Nothing was changed. Make sure that your iPhone has free space, then try again.")
            }
            .onAppear { if isSheet { store.openSheets += 1 } }
            .onDisappear { if isSheet { store.openSheets -= 1 } }
    }
}

extension View {
    func showsSaveErrors(inSheet isSheet: Bool) -> some View {
        modifier(SaveErrorAlert(isSheet: isSheet))
    }
}
