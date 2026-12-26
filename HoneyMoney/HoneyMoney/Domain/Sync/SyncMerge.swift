import Foundation

nonisolated enum SyncMerge {
    static func merge(base: SyncItem?, local: SyncRecord, remote: SyncRecord) -> SyncRecord {
        let isLocalLater = local.updatedAt > remote.updatedAt
        let item: SyncItem
        switch (local.item, remote.item) {
        case (.expense(let mine), .expense(let theirs)):
            item = .expense(ThreeWayMerge(base: base?.expense, local: mine, remote: theirs, isLocalLater: isLocalLater).merged)
        case (.category(let mine), .category(let theirs)):
            item = .category(ThreeWayMerge(base: base?.category, local: mine, remote: theirs, isLocalLater: isLocalLater).merged)
        case (.fixedCost(let mine), .fixedCost(let theirs)):
            item = .fixedCost(ThreeWayMerge(base: base?.fixedCost, local: mine, remote: theirs, isLocalLater: isLocalLater).merged)
        case (.person(let mine), .person(let theirs)):
            item = .person(ThreeWayMerge(base: base?.person, local: mine, remote: theirs, isLocalLater: isLocalLater).merged)
        case (.settings(let mine), .settings(let theirs)):
            item = .settings(ThreeWayMerge(base: base?.settings, local: mine, remote: theirs, isLocalLater: isLocalLater).merged)
        default:
            return remote
        }
        return SyncRecord(item, updatedAt: max(local.updatedAt, remote.updatedAt))
    }
}

nonisolated extension SyncItem {
    var expense: Expense? {
        if case .expense(let expense) = self { expense } else { nil }
    }

    var category: Category? {
        if case .category(let category) = self { category } else { nil }
    }

    var fixedCost: FixedCost? {
        if case .fixedCost(let cost) = self { cost } else { nil }
    }

    var person: Person? {
        if case .person(let person) = self { person } else { nil }
    }

    var settings: HouseholdSettings? {
        if case .settings(let settings) = self { settings } else { nil }
    }
}
