import Foundation

nonisolated enum ReportScope: String, CaseIterable, Sendable {
    case everyday, all
}

nonisolated struct CategoryTotal: Identifiable, Hashable, Sendable {
    let id: String
    let amountVND: Int
}

nonisolated struct PeriodTotal: Identifiable, Hashable, Sendable {
    let period: ReportPeriod
    let amountVND: Int

    var id: ReportPeriod { period }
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

    func history(today: Day) -> ClosedRange<Day> {
        min((expenses.lazy.map(\.day) + hiddenMajor.lazy.map(\.day)).min() ?? today, today)...today
    }

    func expenses(in days: ClosedRange<Day>) -> [Expense] {
        expenses.filter { days.contains($0.day) }
    }

    func hiddenMajor(in days: ClosedRange<Day>, categoryIds: Set<String> = []) -> [Expense] {
        hiddenMajor.filter { days.contains($0.day) && Self.isIncluded($0, in: categoryIds) }
    }

    func total(in days: ClosedRange<Day>) -> Int {
        expenses.reduce(0) { days.contains($1.day) ? $0 + $1.amountVND : $0 }
    }

    func categoryTotals(in days: ClosedRange<Day>, categoryIds: Set<String> = []) -> [CategoryTotal] {
        var totals: [String: Int] = [:]
        for expense in expenses where days.contains(expense.day) && Self.isIncluded(expense, in: categoryIds) {
            totals[expense.categoryId, default: 0] += expense.amountVND
        }
        return totals
            .filter { $0.value > 0 }
            .map { CategoryTotal(id: $0.key, amountVND: $0.value) }
            .sorted { $0.amountVND == $1.amountVND ? $0.id < $1.id : $0.amountVND > $1.amountVND }
    }

    func personTotals(in days: ClosedRange<Day>) -> [String?: Int] {
        var totals: [String?: Int] = [:]
        for expense in expenses where days.contains(expense.day) {
            totals[expense.paidBy, default: 0] += expense.amountVND
        }
        return totals
    }

    func totals(of periods: [ReportPeriod], categoryIds: Set<String> = []) -> [PeriodTotal] {
        var months: [YearMonth: Int] = [:]
        for expense in expenses where Self.isIncluded(expense, in: categoryIds) {
            months[expense.day.yearMonth, default: 0] += expense.amountVND
        }
        return periods.map { period in
            switch period {
            case .month(let month):
                PeriodTotal(period: period, amountVND: months[month] ?? 0)
            case .year(let year):
                PeriodTotal(period: period, amountVND: (1...12).reduce(0) { $0 + (months[YearMonth(year: year, month: $1)] ?? 0) })
            }
        }
    }

    func dayTotals(in month: YearMonth) -> [Day: Int] {
        var totals: [Day: Int] = [:]
        for expense in expenses where expense.day.yearMonth == month {
            totals[expense.day, default: 0] += expense.amountVND
        }
        return totals
    }

    func compare(_ current: ReportPeriod, with other: ReportPeriod) -> Comparison {
        Comparison(current: total(in: current.days), previous: total(in: other.days))
    }

    private static func isIncluded(_ expense: Expense, in categoryIds: Set<String>) -> Bool {
        categoryIds.isEmpty || categoryIds.contains(expense.categoryId)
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
