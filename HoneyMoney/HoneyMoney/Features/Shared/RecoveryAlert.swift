import SwiftUI

private struct RecoveryAlert: ViewModifier {
    let store: LedgerStore
    @Bindable var recovery: StartRecovery
    let inbox: InvitationInbox

    func body(content: Content) -> some View {
        content.alert(title, isPresented: isPresented, presenting: recovery.offer) { offer in
            switch offer {
            case .household(let household):
                Button("Use shared expenses") {
                    Task { await recovery.use(household, in: store) }
                }
                Button("Not now", role: .cancel) { recovery.finish() }
            case .backup(let backup):
                Button("Restore") {
                    Task { await recovery.use(backup, in: store) }
                }
                Button("Not now", role: .cancel) { recovery.finish() }
            case .person:
                ForEach(store.people) { person in
                    Button(person.name) { store.ownerId = person.id }
                }
            }
        } message: { offer in
            switch offer {
            case .household:
                Text("Your iCloud account already has shared expenses. New expenses on this iPhone are kept.")
            case .backup(let backup):
                Text("The backup of \(date(backup)) has \(backup.ledger.expenses.count) expenses. Changes after that day are not in it. New expenses on this iPhone are kept.")
            case .person:
                EmptyView()
            }
        }
    }

    private var title: LocalizedStringKey {
        switch recovery.offer {
        case .household, nil: "Shared expenses found"
        case .backup: "Backup found"
        case .person: "Whose iPhone is this?"
        }
    }

    private var isPresented: Binding<Bool> {
        Binding(
            get: { recovery.offer != nil && inbox.request == nil && !(store.sync?.isWorking ?? false) },
            set: { if !$0 { recovery.offer = nil } }
        )
    }

    private func date(_ backup: FoundBackup) -> String {
        backup.day.date(in: .localGregorian).formatted(date: .abbreviated, time: .omitted)
    }
}

extension View {
    @ViewBuilder func offersRecovery(_ store: LedgerStore) -> some View {
        if let recovery = store.recovery {
            modifier(RecoveryAlert(store: store, recovery: recovery, inbox: .shared))
        } else {
            self
        }
    }
}
