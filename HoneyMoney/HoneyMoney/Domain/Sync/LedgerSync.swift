import Foundation

nonisolated extension Ledger {
    var syncItems: [SyncItem] {
        [.settings(householdSettings)] + people.map(SyncItem.person) + categories.map(SyncItem.category)
            + fixedCosts.map(SyncItem.fixedCost) + expenses.map(SyncItem.expense)
    }

    func syncItems(named names: some Sequence<String>) -> [String: SyncItem] {
        var ids: [SyncKind: Set<String>] = [:]
        for name in names {
            guard let (kind, id) = SyncKind.parse(name) else { continue }
            ids[kind, default: []].insert(id)
        }
        var found: [SyncItem] = []
        if let wanted = ids[.expense] { found += expenses.lazy.filter { wanted.contains($0.id) }.map(SyncItem.expense) }
        if let wanted = ids[.category] { found += categories.filter { wanted.contains($0.id) }.map(SyncItem.category) }
        if let wanted = ids[.fixedCost] { found += fixedCosts.filter { wanted.contains($0.id) }.map(SyncItem.fixedCost) }
        if let wanted = ids[.person] { found += people.filter { wanted.contains($0.id) }.map(SyncItem.person) }
        if ids[.settings] != nil { found.append(.settings(householdSettings)) }
        return Dictionary(found.map { ($0.recordName, $0) }, uniquingKeysWith: { first, _ in first })
    }

    mutating func put(_ items: [SyncItem]) {
        var positions = Dictionary(expenses.enumerated().map { ($1.id, $0) }, uniquingKeysWith: { first, _ in first })
        for item in items {
            switch item {
            case .expense(let expense):
                if let position = positions[expense.id] {
                    expenses[position] = expense
                } else {
                    expenses.append(expense)
                    positions[expense.id] = expenses.count - 1
                }
            case .category(let category):
                apply([.putCategory(category)])
            case .fixedCost(let cost):
                apply([.putFixedCost(cost)])
            case .person(let person):
                apply([.putPerson(person)])
            case .settings(let settings):
                majorLimit = settings.majorLimit
                householdOwnerId = settings.ownerId
            }
        }
    }

    mutating func exchangePeople(_ first: String, _ second: String) {
        func exchanged(_ id: String?) -> String? {
            id == first ? second : id == second ? first : id
        }
        for index in expenses.indices {
            expenses[index].paidBy = exchanged(expenses[index].paidBy)
            expenses[index].enteredBy = exchanged(expenses[index].enteredBy)
            expenses[index].updatedBy = exchanged(expenses[index].updatedBy)
        }
        for index in fixedCosts.indices {
            fixedCosts[index].paidBy = exchanged(fixedCosts[index].paidBy)
        }
    }

    func restoring(_ backup: Ledger, now: Date) -> Ledger {
        var result = backup
        result.householdOwnerId = householdOwnerId
        let known = Dictionary(expenses.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        for index in result.expenses.indices where known[result.expenses[index].id].map({ $0 != result.expenses[index] }) ?? false {
            result.expenses[index].updatedAt = now
        }
        let kept = Set(backup.expenses.map(\.id))
        result.expenses += expenses.filter { !kept.contains($0.id) }.map { expense in
            var removed = expense
            guard removed.deletedAt == nil else { return removed }
            removed.deletedAt = now
            removed.updatedAt = now
            return removed
        }
        let categoryIds = Set(backup.categories.map(\.id))
        result.categories += categories.filter { !categoryIds.contains($0.id) }.map { category in
            var archived = category
            archived.archivedAt = category.archivedAt ?? now
            return archived
        }
        let costIds = Set(backup.fixedCosts.map(\.id))
        result.fixedCosts += fixedCosts.filter { !costIds.contains($0.id) }.map { cost in
            var archived = cost
            archived.archivedAt = cost.archivedAt ?? now
            return archived
        }
        let personIds = Set(backup.people.map(\.id))
        result.people += people.filter { !personIds.contains($0.id) }
        return result
    }

    private var householdSettings: HouseholdSettings {
        HouseholdSettings(majorLimit: majorLimit, ownerId: householdOwnerId)
    }
}

nonisolated extension LedgerChange {
    var recordNames: [String] {
        switch self {
        case .addExpense(let expense), .updateExpense(_, let expense): [SyncItem.expense(expense).recordName]
        case .putCategory(let category): [SyncItem.category(category).recordName]
        case .putFixedCost(let cost): [SyncItem.fixedCost(cost).recordName]
        case .putPerson(let person): [SyncItem.person(person).recordName]
        case .setMajorLimit: [SyncKind.settings.recordName(id: HouseholdSettings.id)]
        case .replaceAll(let ledger): ledger.syncItems.map(\.recordName)
        }
    }
}
