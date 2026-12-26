import Foundation

nonisolated enum SyncKind: String, Codable, CaseIterable, Sendable {
    case expense = "Expense"
    case category = "Category"
    case fixedCost = "FixedCost"
    case person = "Person"
    case settings = "HouseholdSettings"

    func recordName(id: String) -> String {
        "\(rawValue):\(id)"
    }

    static func sendsBefore(_ first: String, _ second: String) -> Bool {
        let left = parse(first)?.kind.sendOrder ?? 0
        let right = parse(second)?.kind.sendOrder ?? 0
        return left == right ? first < second : left < right
    }

    private var sendOrder: Int {
        switch self {
        case .settings: 0
        case .person: 1
        case .category: 2
        case .fixedCost: 3
        case .expense: 4
        }
    }

    static func parse(_ recordName: String) -> (kind: SyncKind, id: String)? {
        guard let separator = recordName.firstIndex(of: ":"),
              let kind = SyncKind(rawValue: String(recordName[..<separator]))
        else { return nil }
        return (kind, String(recordName[recordName.index(after: separator)...]))
    }
}

nonisolated struct HouseholdSettings: Codable, Hashable, Sendable {
    static let id = "settings"

    var majorLimit: Int
    var ownerId: String?
}

nonisolated enum SyncItem: Codable, Hashable, Sendable {
    case expense(Expense)
    case category(Category)
    case fixedCost(FixedCost)
    case person(Person)
    case settings(HouseholdSettings)

    var kind: SyncKind {
        switch self {
        case .expense: .expense
        case .category: .category
        case .fixedCost: .fixedCost
        case .person: .person
        case .settings: .settings
        }
    }

    var recordName: String {
        switch self {
        case .expense(let expense): kind.recordName(id: expense.id)
        case .category(let category): kind.recordName(id: category.id)
        case .fixedCost(let cost): kind.recordName(id: cost.id)
        case .person(let person): kind.recordName(id: person.id)
        case .settings: kind.recordName(id: HouseholdSettings.id)
        }
    }
}

nonisolated struct SyncRecord: Codable, Hashable, Sendable {
    let item: SyncItem
    let updatedAt: Date

    init(_ item: SyncItem, updatedAt: Date) {
        self.item = item
        if case .expense(let expense) = item {
            self.updatedAt = expense.updatedAt
        } else {
            self.updatedAt = updatedAt
        }
    }
}
