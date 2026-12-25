import Foundation

nonisolated enum CategoryDefaults {
    static let othersId = "others"

    static let all: [Category] = [
        make("Breakfast", "cup.and.saucer", .orange),
        make("Lunch", "fork.knife", .green),
        make("Dinner", "takeoutbag.and.cup.and.straw", .indigo),
        make("Restaurant", "wineglass", .red),
        make("Supermarket", "cart", .mint),
        make("Transportation", "car", .blue),
        make("Gas", "fuelpump", .brown),
        make("General Shopping", "bag", .pink),
        make("Clothes", "tshirt", .purple),
        make("Cosmetic", "sparkles", .pink),
        make("Hair", "scissors", .teal),
        make("Entertainment", "popcorn", .yellow),
        make("Holiday", "airplane", .cyan),
        make("Family", "figure.2.and.child.holdinghands", .orange),
        make("Medical", "cross.case", .red),
        make("Education", "book", .blue),
        make("Electronic", "desktopcomputer", .gray),
        make("Housing expenses", "house", .brown),
        make("Electric bill", "bolt", .yellow),
        make("Water bill", "drop", .cyan),
        make("Internet", "wifi", .indigo),
        make("Maid", "washer", .teal),
        make("Others", "ellipsis.circle", .gray)
    ].enumerated().map { index, category in
        var ordered = category
        ordered.order = index
        return ordered
    }

    private static func make(_ name: String, _ symbol: String, _ color: CategoryColor) -> Category {
        let id = name.lowercased().replacingOccurrences(of: " ", with: "-")
        return Category(id: id, name: name, symbol: symbol, color: color, order: 0)
    }
}
