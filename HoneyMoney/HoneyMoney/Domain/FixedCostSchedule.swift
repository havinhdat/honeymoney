import Foundation

nonisolated struct FixedCostOccurrence: Identifiable, Hashable, Sendable {
    let fixedCost: FixedCost
    let month: YearMonth
    let day: Day

    var id: String {
        fixedCost.expenseId(for: month)
    }
}

nonisolated enum FixedCostSchedule {
    static func occurrences(of cost: FixedCost, through today: Day) -> [FixedCostOccurrence] {
        guard cost.archivedAt == nil else { return [] }
        var result: [FixedCostOccurrence] = []
        var month = cost.start.yearMonth
        while month <= today.yearMonth {
            let nominal = month.clampedDay(cost.dayOfMonth)
            let actual = cost.movesWeekendToMonday ? nominal.weekendMovedToMonday : nominal
            let isInRange = nominal >= cost.start && (cost.end.map { nominal <= $0 } ?? true)
            let isNew = cost.createsAfter.map { actual > $0 } ?? true
            if isInRange && isNew && actual <= today {
                result.append(FixedCostOccurrence(fixedCost: cost, month: month, day: actual))
            }
            month = month.adding(months: 1)
        }
        return result
    }

    static func missing(costs: [FixedCost], existingIds: Set<String>, through today: Day) -> [FixedCostOccurrence] {
        costs
            .flatMap { occurrences(of: $0, through: today) }
            .filter { !existingIds.contains($0.id) }
            .sorted { ($0.day, $0.id) < ($1.day, $1.id) }
    }

    static func nextDay(of cost: FixedCost, after today: Day) -> Day? {
        guard cost.isActive(on: today) else { return nil }
        let firstMonth = max(cost.start.yearMonth, today.yearMonth.adding(months: -1))
        return (0...3).lazy
            .map { firstMonth.adding(months: $0) }
            .compactMap { month -> Day? in
                let nominal = month.clampedDay(cost.dayOfMonth)
                guard nominal >= cost.start, cost.end.map({ nominal <= $0 }) ?? true else { return nil }
                let actual = cost.movesWeekendToMonday ? nominal.weekendMovedToMonday : nominal
                return actual > today ? actual : nil
            }
            .first
    }

    static func expense(for occurrence: FixedCostOccurrence, amountVND: Int, enteredBy: String?, now: Date) -> Expense {
        Expense(
            id: occurrence.id,
            amountVND: amountVND,
            day: occurrence.day,
            categoryId: occurrence.fixedCost.categoryId,
            memo: occurrence.fixedCost.memo,
            paidBy: occurrence.fixedCost.paidBy,
            enteredBy: enteredBy,
            fixedCostId: occurrence.fixedCost.id,
            createdAt: now
        )
    }
}
