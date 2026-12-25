import Foundation
import Testing
@testable import HoneyMoney

struct ExpenseTests {
    @Test func majorTurnsOnAtTheLimit() {
        var below = TestData.expense(9_999_999, on: "2026-12-01", category: "holiday")
        var at = TestData.expense(10_000_000, on: "2026-12-01")
        below.applyMajorLimit(10_000_000)
        at.applyMajorLimit(10_000_000)
        #expect(!below.isMajor)
        #expect(at.isMajor)
    }

    @Test func userChoiceStaysAfterAmountChange() {
        var expense = TestData.expense(20_000_000, on: "2026-12-01")
        expense.chooseMajor(false)
        expense.amountVND = 50_000_000
        expense.applyMajorLimit(10_000_000)
        #expect(!expense.isMajor)
    }

    @Test func fixedCostIsNotMajorByDefault() {
        var expense = TestData.expense(20_000_000, on: "2026-12-01", fixedCostId: "rent")
        expense.applyMajorLimit(10_000_000)
        #expect(!expense.isMajor)
    }

    @Test func recentCategoriesComeFirst() {
        let categories = Array(CategoryDefaults.all.prefix(3))
        let expenses = [
            TestData.expense(1, on: "2026-12-20", category: "dinner"),
            TestData.expense(1, on: "2026-12-21", category: "dinner"),
            TestData.expense(1, on: "2026-12-21", category: "lunch"),
            TestData.expense(1, on: "2020-01-01", category: "breakfast")
        ]
        let ranked = CategoryRanking.byRecentUse(categories, expenses: expenses, today: TestData.day("2026-12-25"))
        #expect(ranked.map(\.id) == ["dinner", "lunch", "breakfast"])
    }

    @Test func sameAmountGivesTheLikelyCategory() {
        let expenses = [
            TestData.expense(25_000, on: "2026-12-20", category: "breakfast"),
            TestData.expense(90_000, on: "2026-12-20", category: "lunch")
        ]
        #expect(CategoryRanking.likely(for: 25_000, expenses: expenses) == ["breakfast"])
        #expect(CategoryRanking.likely(for: 0, expenses: expenses).isEmpty)
    }

    @Test(arguments: [1, 60])
    func addingTheSameExpenseTwiceKeepsOne(copies: Int) {
        var ledger = Ledger.initial
        let expense = TestData.expense(5, on: "2026-12-01")
        ledger.apply(Array(repeating: .addExpense(expense), count: copies))
        ledger.apply([.addExpense(expense)])
        #expect(ledger.expenses.count == 1)
    }
}
