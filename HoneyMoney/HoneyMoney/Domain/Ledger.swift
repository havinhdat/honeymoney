import Foundation

nonisolated struct Ledger: Codable, Hashable, Sendable {
    static let currentVersion = 1
    static let defaultMajorLimit = 10_000_000

    var version = currentVersion
    var people: [Person]
    var categories: [Category]
    var fixedCosts: [FixedCost]
    var expenses: [Expense]
    var majorLimit: Int
    var householdOwnerId: String?

    static let initial = Ledger(
        people: [.first, .second],
        categories: CategoryDefaults.all,
        fixedCosts: [],
        expenses: [],
        majorLimit: defaultMajorLimit
    )
}

nonisolated enum LedgerChange: Hashable, Sendable {
    case addExpense(Expense)
    case updateExpense(from: Expense, to: Expense)
    case putCategory(Category)
    case putFixedCost(FixedCost)
    case putPerson(Person)
    case setMajorLimit(Int)
    case replaceAll(Ledger)
}

nonisolated extension Ledger {
    mutating func apply(_ changes: [LedgerChange]) {
        let isBulk = changes.count > 50
        var expenseIndex: [String: Int] = isBulk
            ? Dictionary(expenses.enumerated().map { ($1.id, $0) }, uniquingKeysWith: { first, _ in first })
            : [:]
        func position(of id: String) -> Int? {
            isBulk ? expenseIndex[id] : expenses.firstIndex { $0.id == id }
        }
        for change in changes {
            switch change {
            case .addExpense(let expense):
                guard position(of: expense.id) == nil else { continue }
                expenses.append(expense)
                if isBulk { expenseIndex[expense.id] = expenses.count - 1 }
            case .updateExpense(_, let expense):
                guard let index = position(of: expense.id) else { continue }
                expenses[index] = expense
            case .putCategory(let category):
                categories.put(category)
            case .putFixedCost(let cost):
                fixedCosts.put(cost)
            case .putPerson(let person):
                people.put(person)
            case .setMajorLimit(let limit):
                majorLimit = limit
            case .replaceAll(let ledger):
                self = ledger
                expenseIndex = isBulk
                    ? Dictionary(expenses.enumerated().map { ($1.id, $0) }, uniquingKeysWith: { first, _ in first })
                    : [:]
            }
        }
    }
}

private nonisolated extension Array where Element: Identifiable {
    mutating func put(_ element: Element) {
        if let index = firstIndex(where: { $0.id == element.id }) {
            self[index] = element
        } else {
            append(element)
        }
    }
}
