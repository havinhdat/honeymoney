import SwiftUI

struct SummarySection<Swipe: Gesture>: View {
    @Environment(LedgerStore.self) private var store
    let report: ReportCalculator
    let period: ReportPeriod
    let swipe: Swipe

    var body: some View {
        Section {
            VStack(alignment: .leading) {
                Text("Spent")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                Text(report.total(in: period).vndText)
                    .font(.title.bold())
                    .monospacedDigit()
                    .contentTransition(.numericText())
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(.rect)
            .simultaneousGesture(swipe)
            .accessibilityElement(children: .combine)
            HiddenMajorLink(expenses: report.hiddenMajor(in: period))
            switch period {
            case .month:
                ComparisonRow(title: "Previous month", other: period.previous, period: period, report: report)
                ComparisonRow(title: "Same month last year", other: period.sameLastYear, period: period, report: report)
            case .year:
                ComparisonRow(title: "Previous year", other: period.previous, period: period, report: report)
            }
        } footer: {
            if period.contains(store.today) && store.today < period.lastDay {
                Text("Compared up to the same day.")
            }
        }
    }
}

private struct ComparisonRow: View {
    @Environment(LedgerStore.self) private var store
    let title: LocalizedStringKey
    let other: ReportPeriod
    let period: ReportPeriod
    let report: ReportCalculator

    var body: some View {
        let comparison = report.compare(period, with: other, today: store.today)
        let hidden = report.hiddenMajorTotal(in: other, comparedWith: period, today: store.today)
        AmountRow {
            Text(title)
        } amount: {
            Text(comparison.previous.vndText)
                .monospacedDigit()
            change(comparison)
                .font(.footnote)
            if hidden > 0 {
                Text("Without \(hidden.vndText) major")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder private func change(_ comparison: Comparison) -> some View {
        if let ratio = comparison.ratio, comparison.difference != 0 {
            let isMore = comparison.difference > 0
            HStack(spacing: 4) {
                Image(systemName: isMore ? "arrow.up.right" : "arrow.down.right")
                    .accessibilityHidden(true)
                Text("\(abs(ratio).formatted(.percent.precision(.fractionLength(0)))) \(isMore ? String(localized: "more") : String(localized: "less")) now")
            }
            .foregroundStyle(isMore ? .red : .green)
        } else if comparison.previous == 0 {
            Text("No expenses to compare")
        } else {
            Text("No change")
        }
    }
}
