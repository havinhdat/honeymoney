import Foundation
import Testing
@testable import HoneyMoney

struct FixedCostTests {
    private func cost(
        day: Int,
        start: String,
        end: String? = nil,
        weekend: Bool = false,
        createsAfter: String? = nil
    ) -> FixedCost {
        FixedCost(
            id: "rent",
            categoryId: "housing",
            prices: [.init(from: TestData.day(start).yearMonth, amountVND: 1_000)],
            dayOfMonth: day,
            start: TestData.day(start),
            end: end.map(TestData.day),
            movesWeekendToMonday: weekend,
            createsAfter: createsAfter.map(TestData.day)
        )
    }

    private func days(_ cost: FixedCost, through today: String) -> [String] {
        FixedCostSchedule.occurrences(of: cost, through: TestData.day(today)).map(\.day.text)
    }

    @Test func createsEachMonthUntilToday() {
        #expect(days(cost(day: 1, start: "2026-10-01"), through: "2026-12-25") == ["2026-10-01", "2026-11-01", "2026-12-01"])
    }

    @Test func neverCreatesAFutureExpense() {
        #expect(days(cost(day: 26, start: "2026-12-01"), through: "2026-12-25").isEmpty)
        #expect(days(cost(day: 25, start: "2026-12-01"), through: "2026-12-25") == ["2026-12-25"])
    }

    @Test func shortMonthUsesItsLastDay() {
        #expect(days(cost(day: 31, start: "2026-01-31"), through: "2026-04-30") == ["2026-01-31", "2026-02-28", "2026-03-31", "2026-04-30"])
    }

    @Test func startAndEndLimitTheRange() {
        #expect(days(cost(day: 10, start: "2026-01-15", end: "2026-03-09"), through: "2026-12-25") == ["2026-02-10"])
    }

    @Test func weekendAtMonthEndMovesIntoNextMonthButKeepsItsId() throws {
        let occurrences = FixedCostSchedule.occurrences(
            of: cost(day: 31, start: "2026-10-01", weekend: true),
            through: TestData.day("2026-11-02")
        )
        let first = try #require(occurrences.first)
        #expect(occurrences.count == 1)
        #expect(first.day == TestData.day("2026-11-02"))
        #expect(first.id == "rent_2026-10")
    }

    @Test func importedMonthsAreNotCreatedAgain() {
        #expect(days(cost(day: 1, start: "2024-01-01", createsAfter: "2026-11-20"), through: "2026-12-25") == ["2026-12-01"])
    }

    @Test func existingOrDeletedExpenseIsNotCreatedAgain() {
        let missing = FixedCostSchedule.missing(
            costs: [cost(day: 1, start: "2026-11-01")],
            existingIds: ["rent_2026-11"],
            through: TestData.day("2026-12-25")
        )
        #expect(missing.map(\.id) == ["rent_2026-12"])
    }

    @Test func priceChangeStartsFromTheChosenMonth() {
        var cost = cost(day: 1, start: "2026-01-01")
        cost.setAmount(2_000, from: YearMonth(year: 2026, month: 6))
        #expect(cost.amount(in: YearMonth(year: 2026, month: 5)) == 1_000)
        #expect(cost.amount(in: YearMonth(year: 2026, month: 6)) == 2_000)
        #expect(cost.amount(in: YearMonth(year: 2027, month: 1)) == 2_000)
    }

    @Test func nextDayStopsAtTheEnd() {
        let today = TestData.day("2026-12-25")
        #expect(FixedCostSchedule.nextDay(of: cost(day: 1, start: "2026-01-01"), after: today) == TestData.day("2027-01-01"))
        #expect(FixedCostSchedule.nextDay(of: cost(day: 1, start: "2026-01-01", end: "2026-12-31"), after: today) == nil)
        #expect(FixedCostSchedule.nextDay(of: cost(day: 26, start: "2026-01-01", weekend: true), after: today) == TestData.day("2026-12-28"))
    }
}
