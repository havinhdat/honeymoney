import Foundation

nonisolated enum ReportScope: String, CaseIterable, Sendable {
    case everyday, all
}

nonisolated enum ReportPeriod: Hashable, Sendable {
    case month(YearMonth)
    case year(Int)

    var firstDay: Day {
        switch self {
        case .month(let month): month.firstDay
        case .year(let year): Day(year: year, month: 1, day: 1)
        }
    }

    var lastDay: Day {
        switch self {
        case .month(let month): month.lastDay
        case .year(let year): Day(year: year, month: 12, day: 31)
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

    func contains(_ day: Day) -> Bool {
        day >= firstDay && day <= lastDay
    }

    func lastComparableDay(of current: ReportPeriod, today: Day) -> Day {
        guard current.contains(today) else { return lastDay }
        switch self {
        case .month(let month): return month.clampedDay(today.day)
        case .year(let year): return YearMonth(year: year, month: today.month).clampedDay(today.day)
        }
    }
}

nonisolated struct CategoryTotal: Identifiable, Hashable, Sendable {
    let id: String
    let amountVND: Int
}

nonisolated struct MonthTotal: Identifiable, Hashable, Sendable {
    let month: YearMonth
    let amountVND: Int

    var id: YearMonth { month }
}

nonisolated struct Comparison: Hashable, Sendable {
    let current: Int
    let previous: Int

    var difference: Int {
        current - previous
    }

    var ratio: Double? {
        previous == 0 ? nil : Double(difference) / Double(previous)
    }
}

nonisolated struct ReportCalculator: Sendable {
    let expenses: [Expense]
    let hiddenMajor: [Expense]

    init(expenses: [Expense], scope: ReportScope, personId: String?) {
        let matching = personId.map { id in expenses.filter { $0.paidBy == id } } ?? expenses
        switch scope {
        case .all:
            self.expenses = matching
            hiddenMajor = []
        case .everyday:
            self.expenses = matching.filter { !$0.isMajor }
            hiddenMajor = matching.filter(\.isMajor)
        }
    }

    func expenses(in period: ReportPeriod) -> [Expense] {
        expenses.filter { period.contains($0.day) }
    }

    func hiddenMajor(in period: ReportPeriod) -> [Expense] {
        hiddenMajor.filter { period.contains($0.day) }
    }

    func hiddenMajor(endingAt last: YearMonth, monthCount: Int, categoryIds: Set<String> = []) -> [Expense] {
        let first = last.adding(months: 1 - monthCount)
        return hiddenMajor.filter {
            $0.day.yearMonth >= first && $0.day.yearMonth <= last
                && (categoryIds.isEmpty || categoryIds.contains($0.categoryId))
        }
    }

    func hiddenMajorTotal(in other: ReportPeriod, comparedWith current: ReportPeriod, today: Day) -> Int {
        let last = other.lastComparableDay(of: current, today: today)
        return hiddenMajor.reduce(0) { $1.day >= other.firstDay && $1.day <= last ? $0 + $1.amountVND : $0 }
    }

    func total(in period: ReportPeriod) -> Int {
        expenses.reduce(0) { period.contains($1.day) ? $0 + $1.amountVND : $0 }
    }

    func categoryTotals(in period: ReportPeriod) -> [CategoryTotal] {
        var totals: [String: Int] = [:]
        for expense in expenses where period.contains(expense.day) {
            totals[expense.categoryId, default: 0] += expense.amountVND
        }
        return totals
            .filter { $0.value > 0 }
            .map { CategoryTotal(id: $0.key, amountVND: $0.value) }
            .sorted { $0.amountVND == $1.amountVND ? $0.id < $1.id : $0.amountVND > $1.amountVND }
    }

    func personTotals(in period: ReportPeriod) -> [String?: Int] {
        var totals: [String?: Int] = [:]
        for expense in expenses where period.contains(expense.day) {
            totals[expense.paidBy, default: 0] += expense.amountVND
        }
        return totals
    }

    func monthTotals(endingAt last: YearMonth, count: Int, categoryIds: Set<String> = []) -> [MonthTotal] {
        let first = last.adding(months: 1 - count)
        var totals: [YearMonth: Int] = [:]
        for expense in expenses {
            let month = expense.day.yearMonth
            guard month >= first, month <= last else { continue }
            guard categoryIds.isEmpty || categoryIds.contains(expense.categoryId) else { continue }
            totals[month, default: 0] += expense.amountVND
        }
        return (0..<count).map { offset in
            let month = first.adding(months: offset)
            return MonthTotal(month: month, amountVND: totals[month] ?? 0)
        }
    }

    func dayTotals(in month: YearMonth) -> [Day: Int] {
        var totals: [Day: Int] = [:]
        for expense in expenses where expense.day.yearMonth == month {
            totals[expense.day, default: 0] += expense.amountVND
        }
        return totals
    }

    func compare(_ current: ReportPeriod, with other: ReportPeriod, today: Day) -> Comparison {
        let currentEnd = current.lastComparableDay(of: current, today: today)
        let otherEnd = other.lastComparableDay(of: current, today: today)
        return Comparison(
            current: total(from: current.firstDay, through: currentEnd),
            previous: total(from: other.firstDay, through: otherEnd)
        )
    }

    private func total(from first: Day, through last: Day) -> Int {
        expenses.reduce(0) { $1.day >= first && $1.day <= last ? $0 + $1.amountVND : $0 }
    }
}

nonisolated enum ChartSlices {
    static let otherId = "chart-other"

    static func largest(_ count: Int, of totals: [CategoryTotal]) -> [CategoryTotal] {
        guard totals.count > count + 1 else { return totals }
        let rest = totals.dropFirst(count).reduce(0) { $0 + $1.amountVND }
        return totals.prefix(count) + [CategoryTotal(id: otherId, amountVND: rest)]
    }
}
