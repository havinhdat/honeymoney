import Foundation

nonisolated enum CategoryColor: String, Codable, CaseIterable, Sendable {
    case red, orange, yellow, green, mint, teal, cyan, blue, indigo, purple, pink, brown, gray
}

nonisolated struct Category: Identifiable, Codable, Hashable, Sendable {
    let id: String
    var name: String
    var symbol: String
    var color: CategoryColor
    var order: Int
    var archivedAt: Date?

    init(
        id: String = UUID().uuidString,
        name: String,
        symbol: String,
        color: CategoryColor,
        order: Int,
        archivedAt: Date? = nil
    ) {
        self.id = id
        self.name = name
        self.symbol = symbol
        self.color = color
        self.order = order
        self.archivedAt = archivedAt
    }

    var isArchived: Bool {
        archivedAt != nil
    }
}
