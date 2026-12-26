import XCTest

final class EntryFlowTests: XCTestCase {
    @MainActor
    private func launch() -> XCUIApplication {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-in-memory"]
        app.launch()
        return app
    }

    @MainActor
    func testAmountAndOneTapSaveAnExpense() {
        let app = launch()
        let amount = app.textFields["amount"]
        XCTAssertTrue(amount.waitForExistence(timeout: 10))
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 5))
        amount.typeText("85")
        app.buttons["category-lunch"].tap()
        XCTAssertTrue(app.buttons["Undo"].waitForExistence(timeout: 5))
        XCTAssertEqual(amount.value as? String, "0")
        XCTAssertTrue(app.keyboards.firstMatch.exists)
    }

    @MainActor
    func testUndoRemovesTheExpense() {
        let app = launch()
        let amount = app.textFields["amount"]
        XCTAssertTrue(amount.waitForExistence(timeout: 10))
        amount.typeText("85")
        app.buttons["category-lunch"].tap()
        app.buttons["Undo"].tap()
        XCTAssertTrue(app.buttons["Undo"].waitForNonExistence(timeout: 5))
        app.buttons["Hide keyboard"].tap()
        app.tabBars.buttons["Expenses"].tap()
        XCTAssertTrue(app.staticTexts["No expenses yet"].waitForExistence(timeout: 5))
    }

    @MainActor
    func testEachScreenOpens() {
        let app = launch()
        let amount = app.textFields["amount"]
        XCTAssertTrue(amount.waitForExistence(timeout: 10))
        amount.typeText("85")
        app.buttons["category-lunch"].tap()
        app.buttons["Hide keyboard"].tap()
        app.tabBars.buttons["Expenses"].tap()
        XCTAssertTrue(app.staticTexts["Today"].waitForExistence(timeout: 5))
        app.buttons["Calendar"].tap()
        app.tabBars.buttons["Reports"].tap()
        XCTAssertTrue(app.staticTexts["Spent"].waitForExistence(timeout: 5))
        app.tabBars.buttons["Settings"].tap()
        for screen in ["Fixed costs", "Categories", "People", "Import and export", "Recently deleted"] {
            app.buttons[screen].tap()
            XCTAssertTrue(app.navigationBars[screen].waitForExistence(timeout: 5))
            app.navigationBars.buttons.firstMatch.tap()
        }
    }

    @MainActor
    func testEachScreenOpensWhileTheKeyboardIsVisible() {
        let app = launch()
        let amount = app.textFields["amount"]
        let keyboard = app.keyboards.firstMatch
        for (button, title) in [("keyboard-expenses", "Expenses"), ("keyboard-reports", "Reports"), ("keyboard-settings", "Settings")] {
            XCTAssertTrue(amount.waitForExistence(timeout: 10))
            XCTAssertTrue(keyboard.waitForExistence(timeout: 5))
            XCTAssertTrue(app.buttons[button].waitForExistence(timeout: 5))
            XCTAssertLessThanOrEqual(app.buttons[button].frame.maxY, keyboard.frame.minY)
            app.buttons[button].tap()
            XCTAssertTrue(app.navigationBars[title].waitForExistence(timeout: 5))
            XCTAssertTrue(keyboard.waitForNonExistence(timeout: 5))
            app.tabBars.buttons["Add"].tap()
        }
        XCTAssertTrue(keyboard.waitForExistence(timeout: 5))
        app.buttons["Hide keyboard"].tap()
        XCTAssertTrue(app.buttons["keyboard-reports"].waitForNonExistence(timeout: 5))
    }

    @MainActor
    func testCalendarFitsTheScreenAndSetsADay() {
        let app = launch()
        let amount = app.textFields["amount"]
        XCTAssertTrue(amount.waitForExistence(timeout: 10))
        amount.typeText("85")
        app.buttons["Today"].tap()
        let calendar = app.datePickers.firstMatch
        XCTAssertTrue(calendar.waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["Close"].isHittable)
        app.buttons["Previous Month"].tap()
        XCTAssertTrue(app.buttons["Next Month"].isHittable)
        XCTAssertGreaterThanOrEqual(calendar.frame.minX, 0)
        XCTAssertLessThanOrEqual(calendar.frame.maxX, app.frame.maxX)
        XCTAssertLessThanOrEqual(calendar.frame.maxY, app.frame.maxY)
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = "01-calendar"
        attachment.lifetime = .keepAlways
        add(attachment)
        calendar.staticTexts["15"].firstMatch.tap()
        XCTAssertTrue(calendar.waitForNonExistence(timeout: 5))
        XCTAssertFalse(app.buttons["Today"].exists)
        XCTAssertEqual(amount.value as? String, "85")
        app.buttons["category-lunch"].tap()
        XCTAssertTrue(app.buttons["Undo"].waitForExistence(timeout: 5))
    }

    @MainActor
    func testMemoIsSavedAndClearedForTheNextExpense() {
        let app = launch()
        let amount = app.textFields["amount"]
        XCTAssertTrue(amount.waitForExistence(timeout: 10))
        amount.typeText("85")
        let memo = app.textFields["memo"]
        memo.tap()
        memo.typeText("Noodles")
        app.buttons["category-lunch"].tap()
        XCTAssertTrue(app.buttons["Undo"].waitForExistence(timeout: 5))
        XCTAssertEqual(memo.value as? String, "Memo")
        XCTAssertTrue(app.keyboards.keys["5"].waitForExistence(timeout: 5))
        app.typeText("40")
        XCTAssertEqual(amount.value as? String, "40")
        app.buttons["Hide keyboard"].tap()
        app.tabBars.buttons["Expenses"].tap()
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label CONTAINS 'Noodles'")).firstMatch.waitForExistence(timeout: 5))
    }

    @MainActor
    func testReturnInTheMemoGoesBackToTheAmount() {
        let app = launch()
        let amount = app.textFields["amount"]
        XCTAssertTrue(amount.waitForExistence(timeout: 10))
        let memo = app.textFields["memo"]
        memo.tap()
        memo.typeText("Noodles\n")
        XCTAssertTrue(app.keyboards.keys["5"].waitForExistence(timeout: 5))
        app.typeText("85")
        XCTAssertEqual(amount.value as? String, "85")
        XCTAssertEqual(memo.value as? String, "Noodles")
    }

    @MainActor
    func testRealNamesReplaceTheDefaultNames() {
        let app = launch()
        let names = app.buttons["Add your names"]
        XCTAssertTrue(names.waitForExistence(timeout: 10))
        names.tap()
        for (field, name) in [("person-1", "Minh"), ("person-2", "Lan")] {
            app.textFields[field].tap()
            app.textFields[field].typeText(name)
        }
        app.buttons["Done"].firstMatch.tap()
        XCTAssertTrue(names.waitForNonExistence(timeout: 5))
        XCTAssertEqual(app.buttons["person"].label, "Minh")
        app.buttons["person"].tap()
        XCTAssertEqual(app.buttons["person"].label, "Lan")
    }

    @MainActor
    func testLongNameKeepsTheMajorButtonOnTheScreen() {
        let app = launch()
        app.buttons["Add your names"].tap()
        app.textFields["person-1"].tap()
        app.textFields["person-1"].typeText("Alexandria Catherine")
        app.buttons["Done"].firstMatch.tap()
        XCTAssertTrue(app.textFields["amount"].waitForExistence(timeout: 5))
        XCTAssertLessThanOrEqual(app.buttons["Major"].frame.maxX, app.frame.maxX)
    }

    @MainActor
    func testNumberPadReturnsAfterACurrencyChoice() {
        let app = launch()
        let amount = app.textFields["amount"]
        XCTAssertTrue(amount.waitForExistence(timeout: 10))
        app.buttons["Currency VND"].tap()
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'JPY'")).firstMatch.tap()
        XCTAssertTrue(app.buttons["Currency JPY"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.keyboards.keys["5"].waitForExistence(timeout: 5))
        amount.typeText("1500")
        app.buttons["category-lunch"].tap()
        XCTAssertTrue(app.buttons["Undo"].waitForExistence(timeout: 5))
    }
}
