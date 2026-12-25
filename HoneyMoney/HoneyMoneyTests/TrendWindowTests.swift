import Foundation
import Testing
@testable import HoneyMoney

struct TrendWindowTests {
    private let today = TestData.day("2026-12-25")
    private var history: ClosedRange<Day> { TestData.day("2021-01-03")...today }

    private func month(_ year: Int, _ month: Int) -> ReportPeriod {
        .month(YearMonth(year: year, month: month))
    }

    @Test func eachRangeHasItsBars() {
        var window = TrendWindow(today: today)
        #expect(window.periods(history: history).first == month(2026, 1))
        #expect(window.periods(history: history).count == 12)
        window.show(.sixMonths, history: history)
        #expect(window.periods(history: history).first == month(2026, 7))
        window.show(.fiveYears, history: history)
        #expect(window.periods(history: history) == (2022...2026).map { .year($0) })
        window.show(.all, history: history)
        #expect(window.periods(history: history) == (2021...2026).map { .year($0) })
    }

    @Test func arrowsMoveOneWindowAndStopAtTheEnds() {
        var window = TrendWindow(today: today)
        #expect(!window.canMoveForward(history: history))
        window.move(by: -1, history: history)
        #expect(window.periods(history: history).last == month(2025, 12))
        for _ in 0..<10 { window.move(by: -1, history: history) }
        #expect(window.periods(history: history).first == month(2021, 1))
        #expect(!window.canMoveBack(history: history))
        for _ in 0..<10 { window.move(by: 1, history: history) }
        #expect(window.periods(history: history).last == month(2026, 12))
    }

    @Test func openingAPeriodSelectsItsBar() {
        let recent = TrendWindow(showing: month(2026, 11), today: today)
        #expect(recent.selected == month(2026, 11))
        #expect(recent.periods(history: history).last == month(2026, 12))
        let old = TrendWindow(showing: month(2023, 4), today: today)
        #expect(old.periods(history: history).last == month(2023, 4))
        let year = TrendWindow(showing: .year(2024), today: today)
        #expect(year.range == .fiveYears)
        #expect(year.shownDays(history: history) == ReportPeriod.year(2024).days)
    }

    @Test func secondTapClearsTheSelection() {
        var window = TrendWindow(today: today)
        window.toggle(month(2026, 3))
        #expect(window.shownDays(history: history) == month(2026, 3).days)
        window.toggle(month(2026, 3))
        #expect(window.shownDays(history: history) == month(2026, 1).days.lowerBound...month(2026, 12).days.upperBound)
    }

    @Test func aBarThatIsNotInTheNewRangeIsCleared() {
        var window = TrendWindow(showing: month(2026, 11), today: today)
        window.show(.sixMonths, history: history)
        #expect(window.selected == month(2026, 11))
        window.show(.fiveYears, history: history)
        #expect(window.selected == nil)
    }

    @Test func monthsOfAYearAreJanuaryToDecember() {
        var window = TrendWindow(showing: .year(2024), today: today)
        window.showMonths(of: 2024)
        #expect(window.periods(history: history) == (1...12).map { month(2024, $0) })
        #expect(window.selected == nil)
        window.move(by: -1, history: history)
        #expect(window.periods(history: history).first == month(2023, 1))
    }

    @Test func goingBackToFiveYearsShowsTheLatestYears() {
        var window = TrendWindow(today: today)
        window.showMonths(of: 2024)
        window.show(.fiveYears, history: history)
        #expect(window.periods(history: history).last == .year(2026))
        window.showMonths(of: 2021)
        window.show(.fiveYears, history: history)
        #expect(window.periods(history: history).last == .year(2021))
    }

    @Test func monthsOfAnUnfinishedYearStartInJanuary() {
        let march = TestData.day("2026-03-10")
        var window = TrendWindow(today: march)
        window.showMonths(of: 2026)
        let history = TestData.day("2021-01-03")...march
        #expect(window.periods(history: history).first == month(2026, 1))
        #expect(!window.canMoveForward(history: history))
        window.move(by: -1, history: history)
        #expect(window.periods(history: history).last == month(2025, 12))
    }
}
