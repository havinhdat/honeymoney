import SwiftUI

private struct SyncFailureAlert: ViewModifier {
    @Bindable var sync: HouseholdSync

    func body(content: Content) -> some View {
        content.alert(
            "Could not share",
            isPresented: Binding(get: { sync.failure != nil }, set: { if !$0 { sync.failure = nil } }),
            presenting: sync.failure
        ) { _ in
            Button("OK", role: .cancel) {}
        } message: { failure in
            Text(text(failure))
        }
    }

    private func text(_ failure: HouseholdSync.Failure) -> LocalizedStringKey {
        switch failure {
        case .noAccount: "Sign in to iCloud in the Settings app, then try again."
        case .notReachable: "iCloud is not available now. Nothing was changed. Try again later."
        case .ownInvitation: "This invitation is from this iCloud account. Open it on the other iPhone."
        case .invitationClosed: "This invitation is not open. Ask for a new one."
        case .noSharedData: "Your iCloud account has no shared expenses. Nothing was changed."
        case .notSaved: "Nothing was changed. Make sure that your iPhone has free space, then try again."
        }
    }
}

private struct JoinDialog: ViewModifier {
    let store: LedgerStore
    let sync: HouseholdSync
    @Bindable var inbox: InvitationInbox

    func body(content: Content) -> some View {
        content.alert(
            "Join the shared expenses?",
            isPresented: Binding(get: { inbox.request != nil }, set: { if !$0 { inbox.request = nil } }),
            presenting: inbox.request
        ) { request in
            Button("Join", role: store.expenses.isEmpty ? nil : .destructive) {
                Task { await sync.join(request) }
            }
            Button("Cancel", role: .cancel) {}
        } message: { _ in
            if store.expenses.isEmpty {
                Text("You will see and edit the same expenses.")
            } else {
                Text("The shared expenses replace the \(store.expenses.count) expenses on this iPhone. To keep them, cancel and export a full backup first.")
            }
        }
    }
}

extension View {
    func showsSyncFailures(_ sync: HouseholdSync) -> some View {
        modifier(SyncFailureAlert(sync: sync))
    }

    @ViewBuilder func answersInvitations(_ store: LedgerStore) -> some View {
        if let sync = store.sync {
            modifier(JoinDialog(store: store, sync: sync, inbox: .shared))
        } else {
            self
        }
    }

    @ViewBuilder func refreshesSync(_ sync: HouseholdSync?) -> some View {
        if let sync, sync.isOn {
            refreshable { await sync.syncNow() }
        } else {
            self
        }
    }
}
