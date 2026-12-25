import SwiftUI

struct ExpenseCalendarView: View {
    @Environment(LedgerStore.self) private var store
    @State private var month: YearMonth?
    @State private var selectedDay: Day?
    @State private var scope = ReportScope.everyday
    @State private var personId: String?
    @State private var edited: Expense?

    var body: some View {
        let shownMonth = month ?? store.today.yearMonth
        let report = ReportCalculator(expenses: store.expenses, scope: scope, personId: personId)
        List {
            Section {
                CalendarMonthView(
                    totals: report.dayTotals(in: shownMonth),
                    today: store.today,
                    month: Binding(get: { shownMonth }, set: { month = $0 }),
                    selectedDay: $selectedDay
                )
                LabeledContent(shownMonth.title, value: report.total(in: ReportPeriod.month(shownMonth).days).vndText)
                    .bold()
                HiddenMajorLink(expenses: report.hiddenMajor(in: ReportPeriod.month(shownMonth).days))
            }
            if let selectedDay {
                let expenses = report.expenses.filter { $0.day == selectedDay }
                Section {
                    if expenses.isEmpty {
                        Text("No expenses")
                            .foregroundStyle(.secondary)
                    }
                    EditableExpenseRows(expenses: expenses, edited: $edited)
                } header: {
                    HStack {
                        Text(selectedDay.title(today: store.today))
                        Spacer()
                        Text(expenses.reduce(0) { $0 + $1.amountVND }.vndText)
                    }
                }
            }
        }
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                ReportFilterMenu(scope: $scope, personId: $personId, showsScope: true)
            }
        }
        .sheet(item: $edited) { ExpenseEditView(expense: $0) }
        .undoesDeletes()
    }
}
