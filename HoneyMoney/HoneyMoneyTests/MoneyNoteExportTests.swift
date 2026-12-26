import Foundation
import Testing
@testable import HoneyMoney

struct MoneyNoteExportTests {
    private func expense(_ amount: Int, _ day: String, _ category: String, memo: String = "", cost: String? = nil) -> Expense {
        var expense = TestData.expense(amount, on: day, category: category, fixedCostId: cost)
        expense.memo = memo
        return expense
    }

    private func tables(_ ledger: Ledger) -> [String: [[String]]] {
        let sections = MoneyNoteExport.text(ledger).components(separatedBy: "\n\n\n").map(CSV.parse)
        return Dictionary(uniqueKeysWithValues: sections.map { ($0[0][0], Array($0.dropFirst(2))) })
    }

    @Test func layoutIsTheSameAsAMoneyNoteBackup() {
        var ledger = Ledger.initial
        ledger.categories = ledger.categories.filter { $0.id == "lunch" }
        ledger.expenses = [expense(85_000, "2026-12-05", "lunch", memo: "Phở, bún\nchả")]
        let lines = MoneyNoteExport.text(ledger).components(separatedBy: "\n")
        #expect(lines[0] == "#DAILY_DATAS")
        #expect(lines[1] == "inputDateString,amount,memo,categoryId,type,createdAt,updatedAt,fixedCostSettingId,accountingId")
        #expect(lines[2].hasPrefix("2026/12/5,85000,\"Phở, bún\\nchả\",28,0,"))
        #expect(lines[2].hasSuffix(",0,1"))
        #expect(Array(lines[3...]) == [
            "", "",
            "#CATEGORIES",
            "id,name,icon,color,type,index,accountingId,originId",
            "28,Lunch,category7,a14aff,0,1,1,28",
            "", "",
            "#FIXED_COST_SETTINGS",
            "id,startDate,endDate,title,amount,categoryId,frequency,type,createdAt,updatedAt,lastInsertedToDailyData,dayOffOption,accountingId",
            "", "",
            "#ACCOUNT_BOOKINGS",
            "id,name,dayStartMonth,monthStartYear,dayStartCalendar,startDateOfMonthOption,themeIndex,initialBalance,isInitialBalanceVisible,currency,selectedMonthOption,includeUnbudgetedExpenses,selected",
            "1,Accounting Book,1,1,2,0,11,0,0,4,0,1,1",
            "", "",
            "#BUDGET_SETTINGS",
            "id,isForThisMonth,time,amount,tempCategoryId,accountingId"
        ])
    }

    @Test func timeHasMillisecondsAndAnOffset() throws {
        var ledger = Ledger.initial
        ledger.expenses = [expense(1_000, "2026-12-05", "lunch")]
        let stamp = try #require(tables(ledger)["#DAILY_DATAS"]?.first?[5])
        #expect(stamp.wholeMatch(of: /\d{4}-\d\d-\d\dT\d\d:\d\d:\d\d\.\d{3}[+-]\d\d:\d\d/) != nil)
    }

    @Test func deletedAndEmptyExpensesAreLeftOut() {
        var ledger = Ledger.initial
        ledger.expenses = [expense(1_000, "2026-12-05", "lunch"), expense(0, "2026-12-05", "lunch")]
        ledger.expenses[0].deletedAt = TestData.now
        #expect(tables(ledger)["#DAILY_DATAS"]?.isEmpty == true)
    }

    @Test func eachExpenseHasACategoryInTheFile() throws {
        var ledger = Ledger.initial
        ledger.categories.append(Category(id: "mn-1", name: "Baby Care", symbol: "stroller", color: .pink, order: 50))
        ledger.categories.append(Category(id: "new", name: "Garden", symbol: "leaf", color: .green, order: 51, archivedAt: TestData.now))
        ledger.categories.append(Category(id: "unused", name: "Unused", symbol: "leaf", color: .green, order: 52, archivedAt: TestData.now))
        ledger.categories.append(Category(id: "copy", name: "Lunch", symbol: "leaf", color: .green, order: 53))
        ledger.expenses = ledger.categories.filter { $0.id != "unused" }.map { expense(1_000, "2026-12-05", $0.id) }
        let tables = tables(ledger)
        let categories = try #require(tables["#CATEGORIES"])
        let ids = categories.map { $0[0] }
        #expect(Set(ids).count == ids.count)
        #expect(Set(tables["#DAILY_DATAS"]?.map { $0[3] } ?? []) == Set(ids))
        #expect(categories.first { $0[1] == "Baby Care" }?[0] == "37")
        #expect(categories.first { $0[1] == "Garden" }?[0] == "101")
        #expect(!categories.contains { $0[1] == "Unused" })
    }

    @Test func runningFixedCostContinuesInMoneyNote() throws {
        var ledger = Ledger.initial
        ledger.fixedCosts = [FixedCost(
            id: "net",
            categoryId: "internet",
            memo: "Wifi",
            prices: [.init(from: YearMonth(year: 2026, month: 10), amountVND: 200_000), .init(from: YearMonth(year: 2026, month: 12), amountVND: 250_000)],
            dayOfMonth: 5,
            start: TestData.day("2026-10-01"),
            movesWeekendToMonday: true
        )]
        ledger.expenses = [
            expense(250_000, "2026-12-07", "internet", memo: "Wifi", cost: "net"),
            expense(200_000, "2026-10-05", "internet", memo: "Wifi", cost: "net")
        ]
        let tables = tables(ledger)
        let row = try #require(tables["#FIXED_COST_SETTINGS"]?.first)
        #expect(Array(row[0...7]) == ["1", "2026/10/5", "", "Wifi", "250000", "31", "6", "0"])
        #expect(Array(row[10...]) == ["2026/12/7", "2", "1"])
        #expect(tables["#DAILY_DATAS"]?.map { $0[7] } == ["1", "1"])
    }

    @Test func endedFixedCostDoesNotContinue() throws {
        var ledger = Ledger.initial
        ledger.fixedCosts = [
            FixedCost(id: "bill", categoryId: "water-bill", asksForAmount: true, dayOfMonth: 1, start: TestData.day("2026-10-01")),
            FixedCost(id: "stopped", categoryId: "internet", dayOfMonth: 1, start: TestData.day("2026-10-01"), archivedAt: TestData.now)
        ]
        ledger.expenses = ["bill", "stopped", "unknown"].flatMap { id in
            [expense(90_000, "2026-10-01", "internet", cost: id), expense(80_000, "2026-11-02", "internet", cost: id)]
        }
        let rows = try #require(tables(ledger)["#FIXED_COST_SETTINGS"])
        #expect(rows.count == 3)
        #expect(rows.allSatisfy { $0[1] == "2026/10/1" && $0[2] == "2026/11/2" && $0[4] == "80000" })
    }
}
