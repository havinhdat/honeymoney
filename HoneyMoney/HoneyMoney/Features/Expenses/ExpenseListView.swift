import SwiftUI

struct ExpenseListView: View {
    private struct DayGroup: Identifiable {
        let day: Day
        let expenses: [Expense]
        var id: Day { day }
        var total: Int { expenses.reduce(0) { $0 + $1.amountVND } }
    }

    private static let pageSize = 200

    @Environment(LedgerStore.self) private var store
    @State private var searchText = ""
    @State private var limit = pageSize
    @State private var edited: Expense?

    var body: some View {
        let found = matches
        let groups = grouped(found.prefix(limit))
        List {
            ForEach(groups) { group in
                Section {
                    EditableExpenseRows(expenses: group.expenses, edited: $edited)
                } header: {
                    HStack {
                        Text(group.day.title(today: store.today))
                        Spacer()
                        Text(group.total.vndText)
                            .monospacedDigit()
                    }
                }
            }
            if found.count > limit {
                ProgressView()
                    .frame(maxWidth: .infinity)
                    .onAppear { limit += Self.pageSize }
                    .id(limit)
            }
        }
        .refreshesSync(store.sync)
        .searchable(text: $searchText, prompt: "Memo or category")
        .onChange(of: searchText) { limit = Self.pageSize }
        .overlay {
            if found.isEmpty {
                if searchText.isEmpty {
                    ContentUnavailableView("No expenses yet", systemImage: "tray", description: Text("Add one in the Add tab, or import your MoneyNote data in Settings."))
                } else {
                    ContentUnavailableView.search(text: searchText)
                }
            }
        }
        .sheet(item: $edited) { ExpenseEditView(expense: $0) }
        .undoesDeletes()
    }

    private var matches: [Expense] {
        let query = SearchQuery(searchText)
        guard !query.isEmpty else { return store.expenses }
        let categoryIds = Set(store.ledger.categories.filter { query.matches($0.name) }.map(\.id))
        return store.expenses.filter { categoryIds.contains($0.categoryId) || query.matches($0.memo) }
    }

    private func grouped(_ expenses: ArraySlice<Expense>) -> [DayGroup] {
        expenses.chunkedByDay.map { DayGroup(day: $0.day, expenses: $0.expenses) }
    }
}

private extension ArraySlice where Element == Expense {
    var chunkedByDay: [(day: Day, expenses: [Expense])] {
        var result: [(day: Day, expenses: [Expense])] = []
        for expense in self {
            if result.last?.day == expense.day {
                result[result.count - 1].expenses.append(expense)
            } else {
                result.append((expense.day, [expense]))
            }
        }
        return result
    }
}
