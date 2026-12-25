import Charts
import SwiftUI

struct TrendChart: View {
    @Environment(LedgerStore.self) private var store
    @Binding var window: TrendWindow
    let report: ReportCalculator
    let categoryIds: Set<String>
    let color: Color

    var body: some View {
        let history = report.history(today: store.today)
        let totals = report.totals(of: window.periods(history: history), categoryIds: categoryIds)
        VStack(alignment: .leading, spacing: 12) {
            Picker("Time", selection: Binding(get: { window.range }, set: { window.show($0, history: history) })) {
                ForEach(TrendRange.allCases, id: \.self) { Text($0.title).tag($0) }
            }
            .pickerStyle(.segmented)
            windowHeader(history: history)
            HStack {
                value(totals)
                Spacer()
                if case .year(let year) = window.selected {
                    Button("Show months") { window.showMonths(of: year) }
                        .buttonStyle(.bordered)
                        .buttonBorderShape(.capsule)
                }
            }
            chart(totals)
        }
        .padding(.vertical, 8)
        .sensoryFeedback(.selection, trigger: window.selected)
    }

    private func windowHeader(history: ClosedRange<Day>) -> some View {
        HStack {
            Button("Earlier", systemImage: "chevron.left") { window.move(by: -1, history: history) }
                .disabled(!window.canMoveBack(history: history))
            Text(window.title(history: history))
                .font(.headline)
                .frame(maxWidth: .infinity)
            Button("Later", systemImage: "chevron.right") { window.move(by: 1, history: history) }
                .disabled(!window.canMoveForward(history: history))
        }
        .labelStyle(.iconOnly)
        .buttonStyle(.borderless)
        .contentShape(.rect)
        .simultaneousGesture(horizontalSwipe { window.move(by: $0, history: history) })
    }

    private func value(_ totals: [PeriodTotal]) -> some View {
        let selected = totals.first { $0.period == window.selected }
        return VStack(alignment: .leading) {
            Text(selected?.period.title ?? averageTitle)
                .font(.subheadline)
                .foregroundStyle(.secondary)
            Text((selected?.amountVND ?? average(totals)).vndText)
                .font(.title2.bold())
                .monospacedDigit()
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("trend-value")
        .accessibilityAdjustableAction { direction in
            let index = totals.firstIndex { $0.period == window.selected }
            let next = switch direction {
            case .increment: index.map { $0 + 1 } ?? 0
            default: index.map { $0 - 1 } ?? totals.count - 1
            }
            guard totals.indices.contains(next) else { return }
            window.select(totals[next].period)
        }
    }

    private func chart(_ totals: [PeriodTotal]) -> some View {
        let average = average(totals)
        let titles = Dictionary(totals.map { ($0.period.key, $0.period.axisTitle) }, uniquingKeysWith: { first, _ in first })
        return Chart {
            ForEach(totals) { total in
                BarMark(x: .value("Time", total.period.key), y: .value("Amount", total.amountVND))
                    .foregroundStyle(color)
                    .opacity(window.selected == nil || window.selected == total.period ? 1 : 0.35)
                    .cornerRadius(3)
                    .accessibilityLabel(total.period.title)
                    .accessibilityValue(total.amountVND.vndText)
            }
            if average > 0 {
                RuleMark(y: .value("Average", average))
                    .lineStyle(StrokeStyle(lineWidth: 1, dash: [4]))
                    .foregroundStyle(.secondary)
            }
        }
        .onChartTouch { touch, proxy in
            guard let key = proxy.value(atX: touch.location.x, as: String.self),
                  let total = totals.first(where: { $0.period.key == key })
            else { return }
            switch touch {
            case .tap: window.toggle(total.period)
            case .hold: window.select(total.period)
            }
        }
        .chartXAxis {
            AxisMarks { value in
                AxisValueLabel {
                    if let key = value.as(String.self), let title = titles[key] { Text(title) }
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
        .accessibilityIdentifier("trend-chart")
    }

    private var averageTitle: String {
        switch window.range {
        case .sixMonths, .oneYear: String(localized: "Average for a month")
        case .fiveYears, .all: String(localized: "Average for a year")
        }
    }

    private func average(_ totals: [PeriodTotal]) -> Int {
        let used = totals.filter { $0.period.firstDay <= store.today }.drop { $0.amountVND == 0 }
        return used.isEmpty ? 0 : used.reduce(0) { $0 + $1.amountVND } / used.count
    }
}

struct TrendDetailHeader: View {
    let window: TrendWindow
    let history: ClosedRange<Day>
    let amountVND: Int

    var body: some View {
        HStack {
            Text(window.selected?.title ?? window.title(history: history))
            Spacer()
            Text(amountVND.vndText)
                .monospacedDigit()
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("trend-detail")
    }
}
