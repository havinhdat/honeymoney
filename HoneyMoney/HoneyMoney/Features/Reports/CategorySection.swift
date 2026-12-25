import SwiftUI

struct CategorySection: View {
    let report: ReportCalculator
    let period: ReportPeriod

    private static let sliceCount = 6

    var body: some View {
        let totals = report.categoryTotals(in: period.days)
        Section("Categories") {
            if totals.isEmpty {
                ContentUnavailableView("No expenses", systemImage: "chart.pie")
            } else {
                CategoryDonut(
                    slices: ChartSlices.largest(Self.sliceCount, of: totals),
                    total: totals.reduce(0) { $0 + $1.amountVND }
                )
                .id(period)
                CategoryTotalRows(totals: totals, report: report) { TrendWindow(showing: period, today: $0) }
            }
        }
    }
}

struct CategoryTotalRows: View {
    @Environment(LedgerStore.self) private var store
    let totals: [CategoryTotal]
    let report: ReportCalculator
    let window: (Day) -> TrendWindow

    var body: some View {
        let sum = totals.reduce(0) { $0 + $1.amountVND }
        ForEach(totals) { total in
            NavigationLink {
                CategoryReportView(categoryId: total.id, report: report, window: window(store.today))
            } label: {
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
            .accessibilityIdentifier("report-\(total.id)")
        }
    }
}
