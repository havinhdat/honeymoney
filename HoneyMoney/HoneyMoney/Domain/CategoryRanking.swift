import Foundation

nonisolated enum CategoryRanking {
    static let recentDays = 60

    static func byRecentUse(_ categories: [Category], expenses: [Expense], today: Day) -> [Category] {
        let firstDay = today.adding(days: -recentDays)
        var counts: [String: Int] = [:]
        for expense in expenses where expense.day >= firstDay && expense.fixedCostId == nil {
            counts[expense.categoryId, default: 0] += 1
        }
        return categories.sorted {
            let left = counts[$0.id] ?? 0
            let right = counts[$1.id] ?? 0
            return left == right ? $0.order < $1.order : left > right
        }
    }

    static func likely(for amountVND: Int, expenses: [Expense], limit: Int = 3) -> Set<String> {
        guard amountVND > 0 else { return [] }
        var scores: [String: Double] = [:]
        for expense in expenses.prefix(1500) where expense.fixedCostId == nil {
            let difference = abs(expense.amountVND - amountVND)
            if difference == 0 {
                scores[expense.categoryId, default: 0] += 5
            } else if difference * 10 < amountVND {
                scores[expense.categoryId, default: 0] += 1
            }
        }
        let best = scores.sorted { $0.value == $1.value ? $0.key < $1.key : $0.value > $1.value }
        return Set(best.prefix(limit).map(\.key))
    }
}
