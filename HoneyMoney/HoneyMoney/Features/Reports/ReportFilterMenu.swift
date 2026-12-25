import SwiftUI

struct ScopePicker: View {
    @Binding var scope: ReportScope

    var body: some View {
        Picker("Expenses to show", selection: $scope) {
            Text("Everyday").tag(ReportScope.everyday)
            Text("All").tag(ReportScope.all)
        }
    }
}

struct ReportFilterMenu: View {
    @Binding var scope: ReportScope
    @Binding var personId: String?
    let showsScope: Bool

    var body: some View {
        Menu {
            if showsScope {
                ScopePicker(scope: $scope)
                    .pickerStyle(.inline)
            }
            PersonPicker(title: "Paid by", personId: $personId, emptyTitle: "Everyone")
                .pickerStyle(.inline)
        } label: {
            Label("Filter", systemImage: isFiltered ? "line.3.horizontal.decrease.circle.fill" : "line.3.horizontal.decrease.circle")
        }
        .accessibilityValue(isFiltered ? Text("On") : Text("Off"))
    }

    private var isFiltered: Bool {
        personId != nil || (showsScope && scope == .all)
    }
}

struct HiddenMajorLink: View {
    let expenses: [Expense]

    var body: some View {
        if !expenses.isEmpty {
            NavigationLink {
                ExpenseGroupView(title: "Major expenses", expenses: expenses)
            } label: {
                Label {
                    VStack(alignment: .leading) {
                        Text("^[\(expenses.count) major expense](inflect: true) hidden")
                        Text(expenses.reduce(0) { $0 + $1.amountVND }.vndText)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                } icon: {
                    Image(systemName: "eye.slash")
                }
            }
        }
    }
}

struct ExpenseGroupView: View {
    @Environment(LedgerStore.self) private var store
    let title: LocalizedStringKey
    let expenses: [Expense]
    @State private var edited: Expense?

    var body: some View {
        let ids = Set(expenses.map(\.id))
        List {
            EditableExpenseRows(expenses: store.expenses.filter { ids.contains($0.id) }, showsDay: true, edited: $edited)
        }
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $edited) { ExpenseEditView(expense: $0) }
        .undoesDeletes()
    }
}
