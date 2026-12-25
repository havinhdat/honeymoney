import Foundation
import Testing
@testable import HoneyMoney

struct ImportTests {
    private let today = TestData.day("2026-12-25")
    private let header = "Date,Category,Amount,Memo,Type,Fixed Cost\n"

    private func plan(_ rows: String, into ledger: Ledger = .initial) throws -> MoneyNoteImport {
        MoneyNoteImport(file: try MoneyNoteFile(text: header + rows), ledger: ledger, today: today, now: TestData.now)
    }

    private func ledger(after rows: String, from ledger: Ledger = .initial) throws -> Ledger {
        var result = ledger
        result.apply(try plan(rows, into: ledger).changes)
        return result
    }

    @Test func importsExpensesWithNoPerson() throws {
        let ledger = try ledger(after: "2026/01/02,Lunch,-50000,Pho,Expense,\n")
        let expense = try #require(ledger.expenses.first)
        #expect(expense.amountVND == 50_000)
        #expect(expense.categoryId == "lunch")
        #expect(expense.memo == "Pho")
        #expect(expense.paidBy == nil)
    }

    @Test func nothingBecomesOthersAndUnknownCategoryIsAdded() throws {
        let ledger = try ledger(after: "2026/01/02,Nothing,-1000,,Expense,\n2026/01/02,Pets,-2000,,Expense,\n")
        #expect(ledger.expenses.first?.categoryId == CategoryDefaults.othersId)
        #expect(ledger.categories.contains { $0.name == "Pets" })
        #expect(!ledger.categories.contains { $0.name == "Nothing" })
    }

    @Test func secondImportAddsNothingAndKeepsRealDuplicates() throws {
        let rows = "2026/01/02,Lunch,-50000,,Expense,\n2026/01/02,Lunch,-50000,,Expense,\n"
        let first = try ledger(after: rows)
        #expect(first.expenses.count == 2)
        let second = try plan(rows, into: first)
        #expect(second.changes.isEmpty)
        #expect(second.knownExpenses == 2)
    }

    @Test func rowRemovedFromANewExportIsDeleted() throws {
        let first = try ledger(after: "2026/01/01,Lunch,-1000,,Expense,\n2026/01/02,Lunch,-50000,,Expense,\n2026/01/03,Lunch,-3000,,Expense,\n")
        let second = try ledger(after: "2026/01/01,Lunch,-1000,,Expense,\n2026/01/02,Lunch,-55000,,Expense,\n2026/01/03,Lunch,-3000,,Expense,\n", from: first)
        #expect(second.expenses.filter { $0.deletedAt == nil }.map(\.amountVND).sorted() == [1_000, 3_000, 55_000])
    }

    @Test func futureRowsBecomeOneEndlessFixedCost() throws {
        let rows = (0..<36).map { offset -> String in
            let month = YearMonth(year: 2026, month: 11).adding(months: offset)
            return "\(month.year)/\(String(format: "%02d", month.month))/01,Others,-540000,Plan,Expense,Fixed Cost\n"
        }.joined()
        let ledger = try ledger(after: rows)
        let cost = try #require(ledger.fixedCosts.first)
        #expect(ledger.expenses.map(\.day.text) == ["2026-11-01", "2026-12-01"])
        #expect(ledger.fixedCosts.count == 1)
        #expect(cost.end == nil)
        #expect(cost.dayOfMonth == 1)
        let existing = Set(ledger.expenses.map(\.id))
        #expect(FixedCostSchedule.missing(costs: [cost], existingIds: existing, through: today).isEmpty)
        let nextMonth = FixedCostSchedule.missing(costs: [cost], existingIds: existing, through: TestData.day("2027-01-05"))
        #expect(nextMonth.map(\.day.text) == ["2027-01-01"])
    }

    @Test func fixedCostKeepsPriceChangeEndAndWeekendMove() throws {
        let rows = """
        2026/09/10,Transportation,-100,Loan,Expense,Fixed Cost
        2026/10/12,Transportation,-100,Loan,Expense,Fixed Cost
        2026/11/10,Transportation,-200,Loan,Expense,Fixed Cost
        2026/12/10,Transportation,-200,Loan,Expense,Fixed Cost

        """
        let cost = try #require(try ledger(after: rows).fixedCosts.first)
        #expect(cost.dayOfMonth == 10)
        #expect(cost.movesWeekendToMonday)
        #expect(cost.end == TestData.day("2026-12-10"))
        #expect(cost.amount(in: YearMonth(year: 2026, month: 10)) == 100)
        #expect(cost.amount(in: YearMonth(year: 2026, month: 12)) == 200)
    }

    @Test func oldEndedFixedCostIsNotRestarted() throws {
        let ledger = try ledger(after: "2024/01/01,Internet,-80000,4g,Expense,Fixed Cost\n")
        #expect(ledger.fixedCosts.isEmpty)
        #expect(ledger.expenses.count == 1)
    }

    @Test func appCreatedFixedExpenseIsNotImportedTwice() throws {
        let rows = (0..<30).map { offset -> String in
            let month = YearMonth(year: 2026, month: 11).adding(months: offset)
            return "\(month.year)/\(String(format: "%02d", month.month))/01,Others,-540000,Plan,Expense,Fixed Cost\n"
        }.joined()
        var ledger = try ledger(after: rows)
        let later = TestData.day("2027-01-05")
        let existing = Set(ledger.expenses.map(\.id))
        for occurrence in FixedCostSchedule.missing(costs: ledger.fixedCosts, existingIds: existing, through: later) {
            ledger.apply([.addExpense(FixedCostSchedule.expense(for: occurrence, amountVND: 540_000, enteredBy: nil, now: TestData.now))])
        }
        #expect(ledger.expenses.count == 3)
        let again = MoneyNoteImport(file: try MoneyNoteFile(text: header + rows), ledger: ledger, today: later, now: TestData.now)
        #expect(again.addedExpenses == 0)
    }

    @Test func incomeAndZeroAreSkipped() throws {
        let plan = try plan("2026/01/01,Lunch,0,,Expense,\n2026/01/01,Salary,500,,Income,\n")
        #expect(plan.skippedRows == 2)
        #expect(plan.addedExpenses == 0)
    }

    @Test func wrongFileOrRowIsRejected() {
        #expect(throws: ImportError.notMoneyNote) { try MoneyNoteFile(text: "a,b\n1,2\n") }
        #expect(throws: ImportError.invalidRow(2)) { try MoneyNoteFile(text: header + "2026/02/30,Lunch,-1,,Expense,\n") }
    }

    private func plan(_ rows: String, into ledger: Ledger, today: String) throws -> MoneyNoteImport {
        MoneyNoteImport(
            file: try MoneyNoteFile(text: header + rows),
            ledger: ledger,
            today: TestData.day(today),
            now: TestData.now.addingTimeInterval(1000)
        )
    }

    private func subscription(_ amounts: [(String, Int)]) -> String {
        amounts.map { "\($0.0.replacingOccurrences(of: "-", with: "/")),Others,-\($0.1),Plan,Expense,Fixed Cost\n" }.joined()
    }

    private func endless(_ amount: (YearMonth) -> Int) -> String {
        subscription((0..<30).map { offset in
            let month = YearMonth(year: 2026, month: 12).adding(months: offset)
            return (month.firstDay.text, amount(month))
        })
    }

    @Test func expenseRemovedByAnImportComesBack() throws {
        let full = "2026/01/01,Lunch,-1000,,Expense,\n2026/01/02,Lunch,-2000,,Expense,\n2026/01/03,Lunch,-3000,,Expense,\n"
        let short = "2026/01/01,Lunch,-1000,,Expense,\n2026/01/03,Lunch,-3000,,Expense,\n"
        var ledger = try ledger(after: short, from: try ledger(after: full))
        #expect(ledger.expenses.count { $0.deletedAt == nil } == 2)
        ledger.apply(try plan(full, into: ledger, today: "2026-12-26").changes)
        #expect(ledger.expenses.count { $0.deletedAt == nil } == 3)
    }

    @Test func expenseDeletedByTheUserStaysDeleted() throws {
        let rows = "2026/01/02,Lunch,-2000,,Expense,\n"
        var ledger = try ledger(after: rows)
        ledger.expenses[0].deletedAt = TestData.now.addingTimeInterval(10)
        ledger.expenses[0].updatedAt = TestData.now.addingTimeInterval(10)
        ledger.expenses[0].updatedBy = Person.first.id
        #expect(try plan(rows, into: ledger, today: "2026-12-26").changes.isEmpty)
    }

    @Test func newFixedCostPriceReplacesTheOneThatTheAppUsed() throws {
        var ledger = try ledger(after: endless { _ in 540_000 })
        let january = TestData.day("2027-01-05")
        for occurrence in FixedCostSchedule.missing(costs: ledger.fixedCosts, existingIds: Set(ledger.expenses.map(\.id)), through: january) {
            ledger.apply([.addExpense(FixedCostSchedule.expense(for: occurrence, amountVND: 540_000, enteredBy: Person.first.id, now: TestData.now))])
        }
        let changed = endless { $0 >= YearMonth(year: 2027, month: 1) ? 600_000 : 540_000 }
        ledger.apply(try plan(changed, into: ledger, today: "2027-01-05").changes)
        #expect(ledger.expenses.sorted { $0.day < $1.day }.map(\.amountVND) == [540_000, 600_000])
        #expect(ledger.fixedCosts.count == 1)
        #expect(ledger.fixedCosts.first?.amount(in: YearMonth(year: 2027, month: 2)) == 600_000)
    }

    @Test func fixedCostStoppedInMoneyNoteStops() throws {
        var ledger = try ledger(after: endless { _ in 540_000 })
        ledger.apply(try plan(subscription([("2026-12-01", 540_000)]), into: ledger, today: "2027-03-05").changes)
        #expect(ledger.fixedCosts.first?.end == TestData.day("2026-12-01"))
    }

    @Test func renamedCategoriesKeepTheirChanges() throws {
        let rows = "2026/01/02,Pets,-2000,,Expense,\n2026/01/02,Lunch,-3000,,Expense,\n"
        var ledger = try ledger(after: rows)
        let pets = try #require(ledger.categories.firstIndex { $0.name == "Pets" })
        let lunch = try #require(ledger.categories.firstIndex { $0.id == "lunch" })
        ledger.categories[pets].name = "Animals"
        ledger.categories[lunch].name = "Midday"
        let next = rows + "2026/01/03,Pets,-1000,,Expense,\n2026/01/03,Lunch,-1000,,Expense,\n"
        let count = ledger.categories.count
        ledger.apply(try plan(next, into: ledger, today: "2026-12-26").changes)
        #expect(ledger.categories.count == count)
        #expect(ledger.categories[pets].name == "Animals")
        #expect(ledger.expenses.count { $0.categoryId == "lunch" } == 2)
    }

    @Test func twoFixedCostsWithTheSameNameStaySeparate() throws {
        let rows = subscription([("2026-11-01", 100), ("2026-11-01", 200), ("2026-12-01", 100), ("2026-12-01", 200)])
        let ledger = try ledger(after: rows)
        #expect(ledger.fixedCosts.count == 2)
        #expect(ledger.expenses.map(\.amountVND).sorted() == [100, 100, 200, 200])
    }

    @Test func endedFixedCostKeepsItsMarkButCreatesNoFixedCost() throws {
        let rows = "2022/01/05,Internet,-200000,Old line,Expense,Fixed Cost\n"
        let first = try ledger(after: rows)
        #expect(first.fixedCosts.isEmpty)
        #expect(first.expenses.first?.fixedCostId != nil)
        var older = first
        older.expenses[0].fixedCostId = nil
        let second = try plan(rows, into: older)
        #expect(second.changedExpenses == 1)
        older.apply(second.changes)
        #expect(older.expenses.first?.fixedCostId == first.expenses.first?.fixedCostId)
        #expect(try plan(rows, into: older).changes.isEmpty)
    }
}
