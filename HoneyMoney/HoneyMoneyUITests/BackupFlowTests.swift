import XCTest

final class BackupFlowTests: XCTestCase {
    @MainActor
    func testBackUpNowShowsTheDay() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-simulated-cloud", URL.temporaryDirectory.appending(path: UUID().uuidString).path]
        app.launch()
        let amount = app.textFields["amount"]
        XCTAssertTrue(amount.waitForExistence(timeout: 10))
        amount.typeText("85")
        app.buttons["category-lunch"].tap()
        XCTAssertTrue(app.buttons["Undo"].waitForExistence(timeout: 5))
        let hideKeyboard = app.buttons["Hide keyboard"]
        if hideKeyboard.waitForExistence(timeout: 2) { hideKeyboard.tap() }
        app.tabBars.buttons["Settings"].tap()
        app.buttons["Import and export"].tap()
        app.buttons["Back up now"].tap()
        let today = Date().formatted(date: .abbreviated, time: .omitted)
        let lastBackup = app.staticTexts.matching(NSPredicate(format: "identifier == 'last-backup' AND label CONTAINS %@", today))
        XCTAssertTrue(lastBackup.firstMatch.waitForExistence(timeout: 5))
        XCTAssertFalse(app.staticTexts["backup-problem"].exists)
        let picture = XCTAttachment(screenshot: app.screenshot())
        picture.name = "backup"
        picture.lifetime = .keepAlways
        add(picture)
    }
}
