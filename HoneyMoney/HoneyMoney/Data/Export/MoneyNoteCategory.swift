import Foundation

nonisolated struct MoneyNoteCategory: Hashable, Sendable {
    let id: Int
    let icon: String
    let color: String

    static let firstNewId = 101
    static let newIcon = "category57"

    static let known: [String: MoneyNoteCategory] = [
        "restaurant": .init(id: 1, icon: "categoryDefault0", color: "ff8700"),
        "general-shopping": .init(id: 2, icon: "categoryDefault1", color: "00b547"),
        "clothes": .init(id: 3, icon: "categoryDefault2", color: "1638a7"),
        "cosmetic": .init(id: 4, icon: "categoryDefault3", color: "ff54a8"),
        "medical": .init(id: 6, icon: "categoryDefault6", color: "61e396"),
        "water-bill": .init(id: 8, icon: "categoryDefault8", color: "09ceff"),
        "transportation": .init(id: 9, icon: "categoryDefault4", color: "a9673c"),
        "housing-expenses": .init(id: 11, icon: "categoryDefault10", color: "ffa400"),
        "electric-bill": .init(id: 18, icon: "category76", color: "ffe666"),
        "supermarket": .init(id: 20, icon: "category1", color: "ff0000"),
        "gas": .init(id: 21, icon: "category-1", color: "00a0f5"),
        "entertainment": .init(id: 23, icon: "category29", color: "4fd800"),
        "family": .init(id: 24, icon: "category43", color: "ff0000"),
        "hair": .init(id: 25, icon: "category54", color: "b46800"),
        "electronic": .init(id: 26, icon: "category36", color: "007aa4"),
        "breakfast": .init(id: 27, icon: "category8", color: "ffe100"),
        "lunch": .init(id: 28, icon: "category7", color: "a14aff"),
        "dinner": .init(id: 29, icon: "category4", color: "2e2e2e"),
        "an-linh-tinh": .init(id: 30, icon: "category5", color: "ff0000"),
        "internet": .init(id: 31, icon: "category71", color: "00a0f5"),
        "education": .init(id: 32, icon: "category45", color: "990ba6"),
        "others": .init(id: 33, icon: "category57", color: "000000"),
        "típ": .init(id: 34, icon: "category30", color: "4fd800"),
        "holiday": .init(id: 35, icon: "category3", color: "00a0f5"),
        "maid": .init(id: 36, icon: "category60", color: "00a0f5"),
        "baby-care": .init(id: 37, icon: "category37", color: "ed54b4")
    ]

    static func assign(to categories: [Category]) -> [String: MoneyNoteCategory] {
        var result: [String: MoneyNoteCategory] = [:]
        var usedIds: Set<Int> = []
        var nextId = firstNewId
        for category in categories {
            let slug = category.name.lowercased().replacingOccurrences(of: " ", with: "-")
            if let match = known[category.id] ?? known[slug], usedIds.insert(match.id).inserted {
                result[category.id] = match
            } else {
                result[category.id] = MoneyNoteCategory(id: nextId, icon: newIcon, color: hex(category.color))
                nextId += 1
            }
        }
        return result
    }

    private static func hex(_ color: CategoryColor) -> String {
        switch color {
        case .red: "ff0000"
        case .orange: "ff8700"
        case .yellow: "ffe100"
        case .green: "00b547"
        case .mint: "61e396"
        case .teal: "007aa4"
        case .cyan: "09ceff"
        case .blue: "00a0f5"
        case .indigo: "1638a7"
        case .purple: "a14aff"
        case .pink: "ff54a8"
        case .brown: "a9673c"
        case .gray: "2e2e2e"
        }
    }
}
