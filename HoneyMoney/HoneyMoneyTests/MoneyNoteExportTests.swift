import Foundation
import Testing
@testable import HoneyMoney

struct MoneyNoteExportTests {
    private var ledger: Ledger {
        var ledger = Ledger.initial
        var lunch = TestData.expense(85_000, on: "2026-12-25", paidBy: Person.first.id, isMajor: true)
        lunch.memo = "Phở, \"đặc biệt\""
        let internet = TestData.expense(200_000, on: "2026-12-05", category: "internet", fixedCostId: "net")
        ledger.expenses = [lunch, internet]
        return ledger
    }

    @Test func layoutIsTheSameAsMoneyNote() {
        let lines = [
            "Date,Category,Amount,Memo,Type,Fixed Cost",
            "2026/12/05,Internet,-200000,,Expense,Fixed Cost",
            "2026/12/25,Lunch,-85000,\"Phở, \"\"đặc biệt\"\"\",Expense,",
            ""
        ]
        #expect(MoneyNoteExport.csv(ledger) == lines.joined(separator: "\n"))
    }

    @Test func importerReadsTheExportedFile() throws {
        let file = try MoneyNoteFile(text: MoneyNoteExport.csv(ledger))
        #expect(file.skipped == 0)
        #expect(file.rows.map(\.amountVND) == [200_000, 85_000])
        #expect(file.rows.map(\.memo) == ["", "Phở, \"đặc biệt\""])
        #expect(file.rows.map(\.isFixedCost) == [true, false])
    }

    @Test func deletedAndEmptyExpensesAreLeftOut() throws {
        var ledger = ledger
        ledger.expenses[0].deletedAt = TestData.now
        ledger.expenses[1].amountVND = 0
        #expect(try MoneyNoteFile(text: MoneyNoteExport.csv(ledger)).rows.isEmpty)
    }

    @Test func lineBreakInAMemoStaysAfterARoundTrip() throws {
        var ledger = ledger
        ledger.expenses[0].memo = "Phở\nBún"
        let text = MoneyNoteExport.csv(ledger)
        #expect(text.contains("Phở\\nBún"))
        let plan = MoneyNoteImport(file: try MoneyNoteFile(text: text), ledger: .initial, today: TestData.day("2026-12-25"), now: TestData.now)
        var copy = Ledger.initial
        copy.apply(plan.changes)
        #expect(copy.expenses.contains { $0.memo == "Phở\nBún" })
    }
}
