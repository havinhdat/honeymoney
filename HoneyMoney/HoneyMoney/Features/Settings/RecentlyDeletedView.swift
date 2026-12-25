import SwiftUI

struct RecentlyDeletedView: View {
    @Environment(LedgerStore.self) private var store

    var body: some View {
        List(store.deletedExpenses) { expense in
            HStack {
                ExpenseRow(expense: expense, showsDay: true)
                Button("Restore", systemImage: "arrow.uturn.backward") {
                    Task { await store.restore(expense) }
                }
                .labelStyle(.iconOnly)
                .buttonStyle(.bordered)
            }
        }
        .overlay {
            if store.deletedExpenses.isEmpty {
                ContentUnavailableView("Nothing deleted", systemImage: "trash")
            }
        }
        .navigationTitle("Recently deleted")
        .navigationBarTitleDisplayMode(.inline)
    }
}

#Preview {
    NavigationStack { RecentlyDeletedView() }
        .previewStore()
}
