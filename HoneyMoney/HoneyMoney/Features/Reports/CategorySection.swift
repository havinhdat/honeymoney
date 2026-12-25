import Charts
import SwiftUI

struct CategorySection: View {
    @Environment(LedgerStore.self) private var store
    let report: ReportCalculator
    let period: ReportPeriod

    private static let sliceCount = 6

    var body: some View {
        let totals = report.categoryTotals(in: period)
        let sum = totals.reduce(0) { $0 + $1.amountVND }
        Section("Categories") {
            if totals.isEmpty {
                ContentUnavailableView("No expenses", systemImage: "chart.pie")
            } else {
                CategoryDonut(slices: ChartSlices.largest(Self.sliceCount, of: totals), total: sum)
                    .id(period)
                ForEach(totals) { total in
                    NavigationLink {
                        CategoryReportView(categoryId: total.id, report: report, period: period)
                    } label: {
                        row(total, sum: sum)
                    }
                }
            }
        }
    }

    private func row(_ total: CategoryTotal, sum: Int) -> some View {
        HStack {
            CategoryIcon(category: store.category(total.id))
            AmountRow {
                Text(store.category(total.id)?.name ?? String(localized: "Unknown category"))
            } amount: {
                Text(total.amountVND.vndText)
                    .monospacedDigit()
                Text((Double(total.amountVND) / Double(sum)).formatted(.percent.precision(.fractionLength(0...1))))
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

private struct CategoryDonut: View {
    @Environment(LedgerStore.self) private var store
    let slices: [CategoryTotal]
    let total: Int
    @State private var selectedAmount: Double?

    private var selected: CategoryTotal? {
        guard let selectedAmount else { return nil }
        var sum = 0.0
        return slices.first { slice in
            sum += Double(slice.amountVND)
            return selectedAmount <= sum
        }
    }

    var body: some View {
        Chart(slices) { slice in
            SectorMark(angle: .value("Amount", slice.amountVND), innerRadius: .ratio(0.62), angularInset: 1.5)
                .cornerRadius(4)
                .foregroundStyle(store.category(slice.id)?.color.color ?? .secondary)
                .opacity(selected == nil || selected == slice ? 1 : 0.35)
                .accessibilityLabel(name(slice))
                .accessibilityValue(slice.amountVND.vndText)
        }
        .chartAngleSelection(value: $selectedAmount)
        .chartBackground { _ in
            VStack {
                Text(selected.map(name) ?? String(localized: "Total"))
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                Text((selected?.amountVND ?? total).compactVNDText)
                    .font(.title2.bold())
                    .monospacedDigit()
                if let selected {
                    Text((Double(selected.amountVND) / Double(total)).formatted(.percent.precision(.fractionLength(0))))
                        .font(.footnote)
                }
            }
            .accessibilityHidden(true)
        }
        .frame(height: 220)
        .padding(.vertical, 8)
        .sensoryFeedback(.selection, trigger: selected?.id)
    }

    private func name(_ slice: CategoryTotal) -> String {
        slice.id == ChartSlices.otherId
            ? String(localized: "All other")
            : store.category(slice.id)?.name ?? String(localized: "Unknown category")
    }
}

struct CategoryReportView: View {
    @Environment(LedgerStore.self) private var store
    let categoryId: String
    let report: ReportCalculator
    let period: ReportPeriod
    @State private var edited: Expense?

    var body: some View {
        let ids = Set(report.expenses(in: period).filter { $0.categoryId == categoryId }.map(\.id))
        let expenses = store.expenses.filter { ids.contains($0.id) }
        List {
            Section("Last 12 months") {
                MonthChart(
                    totals: report.monthTotals(endingAt: min(period.lastMonth, store.today.yearMonth), count: 12, categoryIds: [categoryId]),
                    color: store.category(categoryId)?.color.color ?? .accentColor
                )
                HiddenMajorLink(expenses: report.hiddenMajor(
                    endingAt: min(period.lastMonth, store.today.yearMonth),
                    monthCount: 12,
                    categoryIds: [categoryId]
                ))
            }
            Section {
                EditableExpenseRows(expenses: expenses, showsDay: true, edited: $edited)
            } header: {
                HStack {
                    Text(period.title)
                    Spacer()
                    Text(expenses.reduce(0) { $0 + $1.amountVND }.vndText)
                }
            }
        }
        .navigationTitle(store.category(categoryId)?.name ?? "")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $edited) { ExpenseEditView(expense: $0) }
        .undoesDeletes()
    }
}
