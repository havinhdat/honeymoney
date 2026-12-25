import Foundation
@testable import HoneyMoney

enum TestData {
    static let now = Date(timeIntervalSince1970: 1_800_000_000)

    static func day(_ text: String) -> Day {
        Day(text: text) ?? Day(year: 1, month: 1, day: 1)
    }

    static func expense(
        _ amount: Int,
        on day: String,
        category: String = "lunch",
        paidBy: String? = nil,
        isMajor: Bool = false,
        fixedCostId: String? = nil
    ) -> Expense {
        Expense(
            amountVND: amount,
            day: Self.day(day),
            categoryId: category,
            paidBy: paidBy,
            isMajor: isMajor,
            fixedCostId: fixedCostId,
            createdAt: now
        )
    }
}
