import Foundation

extension ReportPeriod {
    var title: String {
        switch self {
        case .month(let month): month.title
        case .year(let year): year.formatted(.number.grouping(.never))
        }
    }

    var axisTitle: String {
        switch self {
        case .month(let month): month.firstDay.date.formatted(.dateTime.month(.narrow))
        case .year: title
        }
    }
}

extension TrendRange {
    var title: String {
        switch self {
        case .sixMonths: String(localized: "6M")
        case .oneYear: String(localized: "1Y")
        case .fiveYears: String(localized: "5Y")
        case .all: String(localized: "All")
        }
    }
}

extension TrendWindow {
    func title(history: ClosedRange<Day>) -> String {
        let days = allDays(history: history)
        switch range {
        case .sixMonths, .oneYear:
            return (days.lowerBound.date..<days.upperBound.date).formatted(.interval.month(.abbreviated).year())
        case .fiveYears, .all:
            let first = ReportPeriod.year(days.lowerBound.year), last = ReportPeriod.year(days.upperBound.year)
            return first == last ? first.title : "\(first.title) – \(last.title)"
        }
    }
}
