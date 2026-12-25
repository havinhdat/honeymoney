import Charts
import SwiftUI

struct TrendSection: View {
    @Environment(LedgerStore.self) private var store
    let report: ReportCalculator
    let period: ReportPeriod
    @State private var categoryIds: Set<String> = []

    var body: some View {
        Section {
            MonthChart(
                totals: report.monthTotals(
                    endingAt: min(period.lastMonth, store.today.yearMonth),
                    count: 12,
                    categoryIds: categoryIds
                ),
                color: .accentColor
            )
            HiddenMajorLink(expenses: report.hiddenMajor(
                endingAt: min(period.lastMonth, store.today.yearMonth),
                monthCount: 12,
                categoryIds: categoryIds
            ))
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
        } header: {
            Text("Last 12 months")
        }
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

struct MonthChart: View {
    let totals: [MonthTotal]
    let color: Color
    @State private var selectedText: String?

    private var selected: MonthTotal? {
        selectedText.flatMap { text in totals.first { $0.month.text == text } }
    }

    private var average: Int {
        let used = totals.drop { $0.amountVND == 0 }
        return used.isEmpty ? 0 : used.reduce(0) { $0 + $1.amountVND } / used.count
    }

    var body: some View {
        VStack(alignment: .leading) {
            Text(selected.map { "\($0.month.title): \($0.amountVND.vndText)" } ?? String(localized: "Average: \(average.vndText)"))
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .monospacedDigit()
            Chart {
                ForEach(totals) { total in
                    BarMark(x: .value("Month", total.month.text), y: .value("Amount", total.amountVND))
                        .foregroundStyle(color)
                        .opacity(selected == nil || selected == total ? 1 : 0.35)
                        .cornerRadius(3)
                        .accessibilityLabel(total.month.title)
                        .accessibilityValue(total.amountVND.vndText)
                }
                if average > 0 {
                    RuleMark(y: .value("Average", average))
                        .lineStyle(StrokeStyle(lineWidth: 1, dash: [4]))
                        .foregroundStyle(.secondary)
                }
            }
            .chartXSelection(value: $selectedText)
            .chartXAxis {
                AxisMarks { value in
                    AxisValueLabel {
                        if let text = value.as(String.self), let month = YearMonth(text: text) {
                            Text(month.firstDay.date.formatted(.dateTime.month(.narrow)))
                        }
                    }
                }
            }
            .chartYAxis {
                AxisMarks { value in
                    AxisGridLine()
                    AxisValueLabel {
                        if let amount = value.as(Int.self) { Text(amount.compactVNDText) }
                    }
                }
            }
            .frame(height: 180)
        }
        .padding(.vertical, 8)
        .sensoryFeedback(.selection, trigger: selected?.id)
    }
}
