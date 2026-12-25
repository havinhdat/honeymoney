import Foundation

nonisolated struct FixedCost: Identifiable, Codable, Hashable, Sendable {
    nonisolated struct Price: Codable, Hashable, Sendable {
        let from: YearMonth
        let amountVND: Int
    }

    let id: String
    var categoryId: String
    var memo: String
    var asksForAmount: Bool
    var prices: [Price]
    var dayOfMonth: Int
    var start: Day
    var end: Day?
    var paidBy: String?
    var movesWeekendToMonday: Bool
    var createsAfter: Day?
    var archivedAt: Date?
    var isEditedByUser = false

    init(
        id: String = UUID().uuidString,
        categoryId: String,
        memo: String = "",
        asksForAmount: Bool = false,
        prices: [Price] = [],
        dayOfMonth: Int,
        start: Day,
        end: Day? = nil,
        paidBy: String? = nil,
        movesWeekendToMonday: Bool = false,
        createsAfter: Day? = nil,
        archivedAt: Date? = nil
    ) {
        self.id = id
        self.categoryId = categoryId
        self.memo = memo
        self.asksForAmount = asksForAmount
        self.prices = prices
        self.dayOfMonth = dayOfMonth
        self.start = start
        self.end = end
        self.paidBy = paidBy
        self.movesWeekendToMonday = movesWeekendToMonday
        self.createsAfter = createsAfter
        self.archivedAt = archivedAt
    }

    func amount(in month: YearMonth) -> Int? {
        let sorted = prices.sorted { $0.from < $1.from }
        return (sorted.last { $0.from <= month } ?? sorted.first)?.amountVND
    }

    mutating func setAmount(_ amountVND: Int, from month: YearMonth) {
        prices.removeAll { $0.from >= month }
        prices.append(Price(from: month, amountVND: amountVND))
    }

    func expenseId(for month: YearMonth) -> String {
        "\(id)_\(month.text)"
    }

    func isActive(on day: Day) -> Bool {
        archivedAt == nil && (end.map { $0 >= day } ?? true)
    }
}
