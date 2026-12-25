import Foundation

nonisolated struct YearMonth: Hashable, Comparable, Sendable {
    let year: Int
    let month: Int

    init(year: Int, month: Int) {
        self.year = year
        self.month = month
    }

    init?(text: String) {
        guard let day = Day(text: text + "-01") else { return nil }
        self = day.yearMonth
    }

    var text: String {
        String(format: "%04d-%02d", locale: Locale(identifier: "en_US_POSIX"), year, month)
    }

    var dayCount: Int {
        switch month {
        case 2: isLeapYear ? 29 : 28
        case 4, 6, 9, 11: 30
        default: 31
        }
    }

    var firstDay: Day {
        Day(year: year, month: month, day: 1)
    }

    var lastDay: Day {
        clampedDay(31)
    }

    func clampedDay(_ day: Int) -> Day {
        Day(year: year, month: month, day: min(max(day, 1), dayCount))
    }

    func adding(months: Int) -> YearMonth {
        let index = year * 12 + month - 1 + months
        return YearMonth(year: index / 12, month: index % 12 + 1)
    }

    static func < (lhs: YearMonth, rhs: YearMonth) -> Bool {
        (lhs.year, lhs.month) < (rhs.year, rhs.month)
    }

    private var isLeapYear: Bool {
        (year.isMultiple(of: 4) && !year.isMultiple(of: 100)) || year.isMultiple(of: 400)
    }
}

extension YearMonth: Codable {
    init(from decoder: any Decoder) throws {
        let container = try decoder.singleValueContainer()
        let text = try container.decode(String.self)
        guard let month = YearMonth(text: text) else {
            throw DecodingError.dataCorruptedError(in: container, debugDescription: "Invalid month")
        }
        self = month
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(text)
    }
}
