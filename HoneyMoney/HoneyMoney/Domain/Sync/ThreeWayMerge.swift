import Foundation

nonisolated struct ThreeWayMerge<Item: Sendable>: Sendable {
    let base: Item?
    let local: Item
    let remote: Item
    let isLocalLater: Bool

    func value<Value: Equatable>(_ path: KeyPath<Item, Value>) -> Value {
        let localValue = local[keyPath: path]
        let remoteValue = remote[keyPath: path]
        if localValue == remoteValue { return remoteValue }
        if let base {
            let baseValue = base[keyPath: path]
            if baseValue == localValue { return remoteValue }
            if baseValue == remoteValue { return localValue }
        }
        return isLocalLater ? localValue : remoteValue
    }
}

nonisolated extension ThreeWayMerge where Item == Expense {
    var merged: Expense {
        if base == nil && local.isUntouched { return remote }
        var result = remote
        let money = value(\.money)
        result.amountVND = money.amountVND
        result.original = money.original
        let major = value(\.major)
        result.isMajor = major.isMajor
        result.isMajorChosenByUser = major.isChosenByUser
        result.day = value(\.day)
        result.categoryId = value(\.categoryId)
        result.memo = value(\.memo)
        result.paidBy = value(\.paidBy)
        result.enteredBy = value(\.enteredBy)
        result.fixedCostId = value(\.fixedCostId)
        result.deletedAt = value(\.deletedAt)
        result.updatedAt = max(local.updatedAt, remote.updatedAt)
        result.updatedBy = isLocalLater ? local.updatedBy : remote.updatedBy
        return result
    }
}

nonisolated extension ThreeWayMerge where Item == Category {
    var merged: Category {
        var result = remote
        result.name = value(\.name)
        result.symbol = value(\.symbol)
        result.color = value(\.color)
        result.order = value(\.order)
        result.archivedAt = value(\.archivedAt)
        return result
    }
}

nonisolated extension ThreeWayMerge where Item == FixedCost {
    var merged: FixedCost {
        var result = remote
        let amount = value(\.amountRule)
        result.asksForAmount = amount.asksForAmount
        result.prices = amount.prices
        result.categoryId = value(\.categoryId)
        result.memo = value(\.memo)
        result.dayOfMonth = value(\.dayOfMonth)
        result.start = value(\.start)
        result.end = value(\.end)
        result.paidBy = value(\.paidBy)
        result.movesWeekendToMonday = value(\.movesWeekendToMonday)
        result.createsAfter = value(\.createsAfter)
        result.archivedAt = value(\.archivedAt)
        result.isEditedByUser = local.isEditedByUser || remote.isEditedByUser
        return result
    }
}

nonisolated extension ThreeWayMerge where Item == Person {
    var merged: Person {
        Person(id: remote.id, name: value(\.name))
    }
}

nonisolated extension ThreeWayMerge where Item == HouseholdSettings {
    var merged: HouseholdSettings {
        HouseholdSettings(majorLimit: value(\.majorLimit), ownerId: value(\.ownerId))
    }
}

private nonisolated struct ExpenseMoney: Equatable {
    let amountVND: Int
    let original: OriginalAmount?
}

private nonisolated struct ExpenseMajor: Equatable {
    let isMajor: Bool
    let isChosenByUser: Bool
}

private nonisolated struct FixedCostAmount: Equatable {
    let asksForAmount: Bool
    let prices: [FixedCost.Price]
}

private nonisolated extension Expense {
    var money: ExpenseMoney {
        ExpenseMoney(amountVND: amountVND, original: original)
    }

    var major: ExpenseMajor {
        ExpenseMajor(isMajor: isMajor, isChosenByUser: isMajorChosenByUser)
    }
}

private nonisolated extension FixedCost {
    var amountRule: FixedCostAmount {
        FixedCostAmount(asksForAmount: asksForAmount, prices: prices)
    }
}
