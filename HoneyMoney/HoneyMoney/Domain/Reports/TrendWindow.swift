import Foundation

nonisolated enum TrendRange: String, CaseIterable, Sendable {
    case sixMonths, oneYear, fiveYears, all

    fileprivate var monthCount: Int {
        switch self {
        case .sixMonths: 6
        case .oneYear: 12
        case .fiveYears, .all: 60
        }
    }
}

nonisolated struct TrendWindow: Hashable, Sendable {
    private(set) var range: TrendRange
    private(set) var selected: ReportPeriod?
    private var lastMonth: YearMonth

    init(range: TrendRange = .oneYear, today: Day) {
        self.range = range
        lastMonth = today.yearMonth
    }

    init(showing period: ReportPeriod, today: Day) {
        switch period {
        case .month: range = .oneYear
        case .year: range = .fiveYears
        }
        lastMonth = today.yearMonth
        selected = period
        if !periods(history: today...today).contains(period) {
            lastMonth = min(period.lastMonth, today.yearMonth)
        }
    }

    func periods(history: ClosedRange<Day>) -> [ReportPeriod] {
        switch range {
        case .sixMonths, .oneYear:
            (0..<range.monthCount).map { .month(lastMonth.adding(months: $0 - range.monthCount + 1)) }
        case .fiveYears:
            (lastMonth.year - 4...lastMonth.year).map { .year($0) }
        case .all:
            (history.lowerBound.year...history.upperBound.year).map { .year($0) }
        }
    }

    func allDays(history: ClosedRange<Day>) -> ClosedRange<Day> {
        let periods = periods(history: history)
        guard let first = periods.first, let last = periods.last else { return history }
        return first.days.lowerBound...last.days.upperBound
    }

    func shownDays(history: ClosedRange<Day>) -> ClosedRange<Day> {
        selected?.days ?? allDays(history: history)
    }

    func canMoveBack(history: ClosedRange<Day>) -> Bool {
        range != .all && allDays(history: history).lowerBound > history.lowerBound
    }

    func canMoveForward(history: ClosedRange<Day>) -> Bool {
        range != .all && lastMonth < history.upperBound.yearMonth
    }

    mutating func move(by steps: Int, history: ClosedRange<Day>) {
        guard steps < 0 ? canMoveBack(history: history) : canMoveForward(history: history) else { return }
        lastMonth = min(lastMonth.adding(months: steps * range.monthCount), history.upperBound.yearMonth)
        selected = nil
    }

    mutating func show(_ range: TrendRange, history: ClosedRange<Day>) {
        self.range = range
        if range == .fiveYears {
            let shownYear = lastMonth.year
            lastMonth = history.upperBound.yearMonth
            if shownYear < lastMonth.year - 4 { lastMonth = YearMonth(year: shownYear, month: 12) }
        }
        if let selected, !periods(history: history).contains(selected) { self.selected = nil }
    }

    mutating func showMonths(of year: Int) {
        range = .oneYear
        lastMonth = YearMonth(year: year, month: 12)
        selected = nil
    }

    mutating func toggle(_ period: ReportPeriod) {
        selected = selected == period ? nil : period
    }

    mutating func select(_ period: ReportPeriod) {
        selected = period
    }
}
