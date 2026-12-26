import Foundation

nonisolated enum SamePurchase {
    private nonisolated struct Key: Hashable {
        let day: Day
        let amountVND: Int
    }

    static func ids(in expenses: [Expense]) -> Set<String> {
        let entered = expenses.filter { $0.fixedCostId == nil && $0.enteredBy != nil }
        return Dictionary(grouping: entered) { Key(day: $0.day, amountVND: $0.amountVND) }
            .values
            .filter { Set($0.map(\.enteredBy)).count > 1 }
            .reduce(into: []) { $0.formUnion($1.map(\.id)) }
    }
}
