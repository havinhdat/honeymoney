import SwiftUI

struct CategoryReportView: View {
    @Environment(LedgerStore.self) private var store
    let categoryId: String
    let report: ReportCalculator
    @State private var window: TrendWindow
    @State private var edited: Expense?

    init(categoryId: String, report: ReportCalculator, window: TrendWindow) {
        self.categoryId = categoryId
        self.report = report
        _window = State(initialValue: window)
    }

    var body: some View {
        let history = report.history(today: store.today)
        let ids = Set(report.expenses(in: window.shownDays(history: history)).lazy.filter { $0.categoryId == categoryId }.map(\.id))
        let expenses = store.expenses.filter { ids.contains($0.id) }
        List {
            Section {
                TrendChart(
                    window: $window,
                    report: report,
                    categoryIds: [categoryId],
                    color: store.category(categoryId)?.color.color ?? .accentColor
                )
                HiddenMajorLink(expenses: report.hiddenMajor(in: window.allDays(history: history), categoryIds: [categoryId]))
            }
            Section {
                if expenses.isEmpty {
                    Text("No expenses")
                        .foregroundStyle(.secondary)
                }
                EditableExpenseRows(expenses: expenses, showsDay: true, edited: $edited)
            } header: {
                TrendDetailHeader(window: window, history: history, amountVND: expenses.reduce(0) { $0 + $1.amountVND })
            }
        }
        .navigationTitle(store.category(categoryId)?.name ?? "")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $edited) { ExpenseEditView(expense: $0) }
        .undoesDeletes()
    }
}

#Preview {
    let ledger = Ledger.sample(today: Day(year: 2026, month: 12, day: 25))
    NavigationStack {
        CategoryReportView(
            categoryId: "lunch",
            report: ReportCalculator(expenses: ledger.expenses, scope: .everyday, personId: nil),
            window: TrendWindow(today: Day(year: 2026, month: 12, day: 25))
        )
    }
    .previewStore()
}
