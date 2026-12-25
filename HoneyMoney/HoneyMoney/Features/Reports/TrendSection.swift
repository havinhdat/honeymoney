import SwiftUI

struct TrendSection: View {
    @Environment(LedgerStore.self) private var store
    let report: ReportCalculator
    @Binding var window: TrendWindow
    @Binding var categoryIds: Set<String>

    var body: some View {
        let history = report.history(today: store.today)
        let totals = report.categoryTotals(in: window.shownDays(history: history), categoryIds: categoryIds)
        Section {
            TrendChart(window: $window, report: report, categoryIds: categoryIds, color: .accentColor)
            HiddenMajorLink(expenses: report.hiddenMajor(in: window.allDays(history: history), categoryIds: categoryIds))
            categoryMenu
        }
        Section {
            if totals.isEmpty {
                Text("No expenses")
                    .foregroundStyle(.secondary)
            }
            CategoryTotalRows(totals: totals, report: report) { _ in window }
        } header: {
            TrendDetailHeader(window: window, history: history, amountVND: totals.reduce(0) { $0 + $1.amountVND })
        }
    }

    private var categoryMenu: some View {
        Menu {
            Button("All categories") { categoryIds = [] }
            ForEach(choices) { category in
                Toggle(isOn: isChosen(category.id)) {
                    Label(category.name, systemImage: category.symbol)
                }
            }
        } label: {
            LabeledContent("Categories", value: selectionText)
        }
        .menuActionDismissBehavior(.disabled)
    }

    private var choices: [Category] {
        store.ledger.categories
            .filter { !$0.isArchived || categoryIds.contains($0.id) }
            .sorted { $0.order < $1.order }
    }

    private var selectionText: String {
        let names = choices.filter { categoryIds.contains($0.id) }.map(\.name)
        return names.isEmpty ? String(localized: "All") : names.formatted(.list(type: .and, width: .narrow))
    }

    private func isChosen(_ id: String) -> Binding<Bool> {
        Binding(
            get: { categoryIds.contains(id) },
            set: { isOn in
                if isOn { categoryIds.insert(id) } else { categoryIds.remove(id) }
            }
        )
    }
}
