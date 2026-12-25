import XCTest

final class ReportFlowTests: XCTestCase {
    @MainActor
    private func launchReports() -> XCUIApplication {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-sample-data"]
        app.launch()
        XCTAssertTrue(app.buttons["Hide keyboard"].waitForExistence(timeout: 15))
        app.buttons["Hide keyboard"].tap()
        app.tabBars.buttons["Reports"].tap()
        return app
    }

    @MainActor
    private func element(_ id: String, in app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: id).firstMatch
    }

    @MainActor
    private func tapFirstSlice(of chart: XCUIElement) {
        chart.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).withOffset(CGVector(dx: 33, dy: -90)).tap()
    }

    @MainActor
    func testTapOnThePieShowsTheCategoryAndStays() {
        let app = launchReports()
        let value = element("category-chart-value", in: app)
        XCTAssertTrue(value.waitForExistence(timeout: 5))
        app.swipeUp(velocity: .slow)
        XCTAssertTrue(value.label.hasPrefix("Total"), value.label)
        let largest = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'report-'")).firstMatch
        let name = String(largest.label.prefix { $0 != "," })
        tapFirstSlice(of: element("category-chart", in: app))
        XCTAssertTrue(value.label.hasPrefix(name), "\(value.label) is not \(name)")
        tapFirstSlice(of: element("category-chart", in: app))
        XCTAssertTrue(value.label.hasPrefix("Total"), value.label)
    }

    @MainActor
    func testTapOnATrendBarShowsThatMonth() {
        let app = launchReports()
        app.swipeUp()
        app.buttons["Trend"].tap()
        let value = element("trend-value", in: app)
        XCTAssertTrue(value.waitForExistence(timeout: 5))
        XCTAssertTrue(value.label.hasPrefix("Average for a month"), value.label)
        let chart = element("trend-chart", in: app)
        chart.coordinate(withNormalizedOffset: CGVector(dx: 0.3, dy: 0.7)).tap()
        XCTAssertFalse(value.label.hasPrefix("Average"), value.label)
        let month = String(value.label.prefix { $0 != "," })
        XCTAssertTrue(element("trend-detail", in: app).label.hasPrefix(month), element("trend-detail", in: app).label)
        app.buttons["5Y"].tap()
        XCTAssertTrue(value.label.hasPrefix("Average for a year"), value.label)
        XCTAssertFalse(app.buttons["Show months"].exists)
        chart.coordinate(withNormalizedOffset: CGVector(dx: 0.8, dy: 0.7)).tap()
        app.buttons["Show months"].tap()
        XCTAssertTrue(value.label.hasPrefix("Average for a month"), value.label)
        XCTAssertFalse(app.buttons["Show months"].exists)
    }

    @MainActor
    func testTapOnACategoryBarShowsTheExpensesOfThatMonth() {
        let app = launchReports()
        let row = app.buttons["report-lunch"]
        for _ in 0..<4 where !row.isHittable { app.swipeUp(velocity: .slow) }
        row.tap()
        let detail = element("trend-detail", in: app)
        XCTAssertTrue(detail.waitForExistence(timeout: 5))
        let first = detail.label
        element("trend-chart", in: app).coordinate(withNormalizedOffset: CGVector(dx: 0.3, dy: 0.7)).tap()
        XCTAssertNotEqual(detail.label, first)
        let month = String(element("trend-value", in: app).label.prefix { $0 != "," })
        XCTAssertTrue(detail.label.hasPrefix(month), detail.label)
    }
}
