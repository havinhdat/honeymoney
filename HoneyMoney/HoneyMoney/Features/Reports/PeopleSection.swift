import Charts
import SwiftUI

struct PeopleSection: View {
    @Environment(LedgerStore.self) private var store
    let report: ReportCalculator
    let period: ReportPeriod

    private struct Row: Identifiable {
        let id: String
        let name: String
        let amountVND: Int
    }

    var body: some View {
        let rows = rows
        let sum = rows.reduce(0) { $0 + $1.amountVND }
        if sum > 0 {
            Section("Paid by") {
                Chart(rows) { row in
                    BarMark(x: .value("Amount", row.amountVND), stacking: .normalized)
                        .foregroundStyle(by: .value("Person", row.name))
                        .accessibilityLabel(row.name)
                        .accessibilityValue(row.amountVND.vndText)
                }
                .chartXAxis(.hidden)
                .frame(height: 64)
                .padding(.vertical, 8)
                ForEach(rows) { row in
                    LabeledContent(row.name) {
                        Text("\(row.amountVND.vndText) · \((Double(row.amountVND) / Double(sum)).formatted(.percent.precision(.fractionLength(0))))")
                            .monospacedDigit()
                    }
                }
            }
        }
    }

    private var rows: [Row] {
        let totals = report.personTotals(in: period.days)
        let known = store.people.map { Row(id: $0.id, name: $0.name, amountVND: totals[$0.id] ?? 0) }
        let unset = Row(id: "", name: String(localized: "Not set"), amountVND: totals[nil] ?? 0)
        return (known + [unset]).filter { $0.amountVND > 0 }
    }
}
