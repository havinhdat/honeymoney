import Foundation

nonisolated struct MoneyNoteFixedCost: Hashable, Sendable {
    let id: Int
    let start: Day
    let end: Day?
    let title: String
    let amountVND: Int
    let categoryId: String
    let lastAdded: Day
    let movesWeekendToMonday: Bool

    static func assign(from ledger: Ledger) -> [String: MoneyNoteFixedCost] {
        let costs = Dictionary(ledger.fixedCosts.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        let groups = Dictionary(grouping: ledger.expenses.filter { $0.fixedCostId != nil }) { $0.fixedCostId ?? "" }
        var result: [String: MoneyNoteFixedCost] = [:]
        for (key, group) in groups.sorted(by: { $0.key < $1.key }) {
            let sorted = group.sorted { $0.day < $1.day }
            guard let first = sorted.first, let last = sorted.last else { continue }
            let continuing = costs[key].flatMap { $0.archivedAt == nil && !$0.asksForAmount ? $0 : nil }
            let isUsed = group.contains { $0.deletedAt == nil && $0.amountVND > 0 }
            guard isUsed || continuing != nil else { continue }
            result[key] = MoneyNoteFixedCost(
                id: result.count + 1,
                start: continuing.map(firstDay) ?? first.day,
                end: continuing == nil ? last.day : continuing?.end,
                title: continuing?.memo ?? last.memo,
                amountVND: continuing?.amount(in: last.day.yearMonth.adding(months: 1)) ?? last.amountVND,
                categoryId: continuing?.categoryId ?? last.categoryId,
                lastAdded: last.day,
                movesWeekendToMonday: continuing?.movesWeekendToMonday ?? false
            )
        }
        return result
    }

    private static func firstDay(of cost: FixedCost) -> Day {
        let day = cost.start.yearMonth.clampedDay(cost.dayOfMonth)
        return day >= cost.start ? day : cost.start.yearMonth.adding(months: 1).clampedDay(cost.dayOfMonth)
    }
}
