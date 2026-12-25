import Foundation
import Testing
@testable import HoneyMoney

struct DayTests {
    @Test func textReadsBackToTheSameDay() {
        #expect(Day(text: "2026-02-28")?.text == "2026-02-28")
        #expect(Day(text: "2021/01/03", separator: "/")?.text == "2021-01-03")
    }

    @Test(arguments: ["2026-02-29", "2026-13-01", "2026-00-10", "2026-1", "", "a-b-c", "2026-04-31"])
    func invalidTextGivesNoDay(text: String) {
        #expect(Day(text: text) == nil)
    }

    @Test func dayDoesNotMoveBetweenTimeZones() {
        var tokyo = Calendar(identifier: .gregorian)
        tokyo.timeZone = .init(secondsFromGMT: 9 * 3600) ?? .gmt
        var newYork = Calendar(identifier: .gregorian)
        newYork.timeZone = .init(secondsFromGMT: -5 * 3600) ?? .gmt
        let day = TestData.day("2026-12-25")
        #expect(Day(day.date(in: tokyo), calendar: tokyo) == day)
        #expect(Day(day.date(in: newYork), calendar: newYork) == day)
    }

    @Test func monthsMoveAcrossYears() {
        #expect(YearMonth(year: 2026, month: 1).adding(months: -1) == YearMonth(year: 2025, month: 12))
        #expect(YearMonth(year: 2026, month: 12).adding(months: 1) == YearMonth(year: 2027, month: 1))
        #expect(YearMonth(year: 2024, month: 2).dayCount == 29)
        #expect(YearMonth(year: 2100, month: 2).dayCount == 28)
    }

    @Test func weekendMovesToMonday() {
        #expect(TestData.day("2026-12-26").weekendMovedToMonday == TestData.day("2026-12-28"))
        #expect(TestData.day("2026-12-27").weekendMovedToMonday == TestData.day("2026-12-28"))
        #expect(TestData.day("2026-12-25").weekendMovedToMonday == TestData.day("2026-12-25"))
    }
}
