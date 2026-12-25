import SwiftUI

struct CategoriesView: View {
    @Environment(LedgerStore.self) private var store
    @State private var edited: Category?

    var body: some View {
        List {
            Section {
                ForEach(store.categories) { category in
                    Button {
                        edited = category
                    } label: {
                        HStack {
                            CategoryIcon(category: category)
                            Text(category.name)
                            Spacer()
                        }
                        .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    .swipeActions {
                        Button("Archive", systemImage: "archivebox") {
                            Task { await store.setArchived(true, category: category) }
                        }
                        .tint(.orange)
                    }
                }
                .onMove { source, destination in
                    var moved = store.categories
                    moved.move(fromOffsets: source, toOffset: destination)
                    Task { await store.reorder(moved) }
                }
            } footer: {
                Text("The Add screen shows the categories that you used most in the last 60 days first. It uses this order for the others.")
            }
            let archived = store.ledger.categories.filter(\.isArchived)
            if !archived.isEmpty {
                Section("Archived") {
                    ForEach(archived) { category in
                        HStack {
                            CategoryIcon(category: category)
                            Text(category.name)
                            Spacer()
                            Button("Restore") {
                                Task { await store.setArchived(false, category: category) }
                            }
                        }
                    }
                }
            }
        }
        .navigationTitle("Categories")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) { EditButton() }
            ToolbarItem(placement: .topBarTrailing) {
                Button("Add category", systemImage: "plus") {
                    let order = (store.ledger.categories.map(\.order).max() ?? -1) + 1
                    edited = Category(name: "", symbol: "tag", color: .orange, order: order)
                }
            }
        }
        .sheet(item: $edited) { CategoryEditView(category: $0) }
    }
}

#Preview {
    NavigationStack { CategoriesView() }
        .previewStore()
}
