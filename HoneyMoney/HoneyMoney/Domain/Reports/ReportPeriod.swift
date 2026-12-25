import Foundation

nonisolated enum ReportPeriod: Hashable, Sendable {
    case month(YearMonth)
    case year(Int)

    var days: ClosedRange<Day> {
        switch self {
        case .month(let month): month.firstDay...month.lastDay
        case .year(let year): Day(year: year, month: 1, day: 1)...Day(year: year, month: 12, day: 31)
        }
    }

    var firstDay: Day { days.lowerBound }

    var lastMonth: YearMonth { days.upperBound.yearMonth }

    var key: String {
        switch self {
        case .month(let month): month.text
        case .year(let year): "\(year)"
        }
    }

    var previous: ReportPeriod {
        moved(by: -1)
    }

    var sameLastYear: ReportPeriod {
        switch self {
        case .month(let month): .month(month.adding(months: -12))
        case .year(let year): .year(year - 1)
        }
    }

    func moved(by steps: Int) -> ReportPeriod {
        switch self {
        case .month(let month): .month(month.adding(months: steps))
        case .year(let year): .year(year + steps)
        }
    }
}
