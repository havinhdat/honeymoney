import Foundation
import Testing
@testable import HoneyMoney

struct ReportTests {
    private let december = ReportPeriod.month(YearMonth(year: 2026, month: 12))

    @Test func everydayHidesMajorAndReportsTheHiddenOnes() {
        let expenses = [
            TestData.expense(100, on: "2026-12-01"),
            TestData.expense(9_000, on: "2026-12-02", category: "holiday", isMajor: true)
        ]
        let everyday = ReportCalculator(expenses: expenses, scope: .everyday, personId: nil)
        let all = ReportCalculator(expenses: expenses, scope: .all, personId: nil)
        #expect(everyday.total(in: december.days) == 100)
        #expect(everyday.hiddenMajor(in: december.days).map(\.amountVND) == [9_000])
        #expect(all.total(in: december.days) == 9_100)
        #expect(all.hiddenMajor(in: december.days).isEmpty)
    }

    @Test func personFilterAppliesToHiddenExpensesToo() {
        let expenses = [
            TestData.expense(100, on: "2026-12-01", paidBy: "a"),
            TestData.expense(200, on: "2026-12-01", paidBy: "b"),
            TestData.expense(900, on: "2026-12-01", paidBy: "b", isMajor: true)
        ]
        let report = ReportCalculator(expenses: expenses, scope: .everyday, personId: "a")
        #expect(report.total(in: december.days) == 100)
        #expect(report.hiddenMajor(in: december.days).isEmpty)
    }

    @Test func currentMonthIsComparedWithTheWholePreviousMonth() {
        let expenses = [
            TestData.expense(100, on: "2026-12-10"),
            TestData.expense(70, on: "2026-11-10"),
            TestData.expense(500, on: "2026-11-30"),
            TestData.expense(900, on: "2026-10-31")
        ]
        let report = ReportCalculator(expenses: expenses, scope: .all, personId: nil)
        #expect(report.compare(december, with: december.previous) == Comparison(current: 100, previous: 570))
    }

    @Test func yearIsComparedWithTheWholePreviousYear() {
        let expenses = [TestData.expense(10, on: "2026-06-01"), TestData.expense(5, on: "2025-01-01"), TestData.expense(7, on: "2025-12-31")]
        let report = ReportCalculator(expenses: expenses, scope: .all, personId: nil)
        #expect(report.compare(.year(2026), with: .year(2025)) == Comparison(current: 10, previous: 12))
    }

    @Test func comparisonWithNothingHasNoRatio() {
        #expect(Comparison(current: 5, previous: 0).ratio == nil)
        #expect(Comparison(current: 5, previous: 10).ratio == -0.5)
    }

    @Test func trendIncludesEmptyMonths() {
        let report = ReportCalculator(
            expenses: [TestData.expense(5, on: "2026-10-01"), TestData.expense(7, on: "2026-12-01", category: "gas")],
            scope: .all,
            personId: nil
        )
        let months = [december.moved(by: -2), december.previous, december]
        #expect(report.totals(of: months).map(\.amountVND) == [5, 0, 7])
        #expect(report.totals(of: months, categoryIds: ["gas"]).map(\.amountVND) == [0, 0, 7])
        #expect(report.totals(of: [.year(2025), .year(2026)]).map(\.amountVND) == [0, 12])
    }

    @Test func slicesKeepTheTotal() {
        let totals = (1...10).reversed().map { CategoryTotal(id: "\($0)", amountVND: $0) }
        let slices = ChartSlices.largest(6, of: totals)
        #expect(slices.count == 7)
        #expect(slices.last?.id == ChartSlices.otherId)
        #expect(slices.map(\.amountVND).reduce(0, +) == 55)
        #expect(ChartSlices.largest(6, of: Array(totals.prefix(7))).count == 7)
    }

    @Test func dayTotalsAddExpensesOfOneDay() {
        let report = ReportCalculator(
            expenses: [TestData.expense(5, on: "2026-12-01"), TestData.expense(6, on: "2026-12-01"), TestData.expense(9, on: "2026-11-30")],
            scope: .all,
            personId: nil
        )
        #expect(report.dayTotals(in: YearMonth(year: 2026, month: 12)) == [TestData.day("2026-12-01"): 11])
    }

    @Test func trendAndComparisonReportTheirHiddenMajorExpenses() {
        let november = december.previous
        let report = ReportCalculator(
            expenses: [
                TestData.expense(900, on: "2026-11-10", category: "holiday", isMajor: true),
                TestData.expense(800, on: "2026-11-28", category: "electronic", isMajor: true)
            ],
            scope: .everyday,
            personId: nil
        )
        #expect(report.hiddenMajor(in: november.days).map(\.amountVND) == [900, 800])
        #expect(report.hiddenMajor(in: ReportPeriod.year(2026).days, categoryIds: ["holiday"]).count == 1)
        #expect(report.hiddenMajor(in: december.days).isEmpty)
    }
}
