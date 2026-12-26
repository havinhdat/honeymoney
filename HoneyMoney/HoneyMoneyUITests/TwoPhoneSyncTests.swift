import XCTest

final class TwoPhoneSyncTests: XCTestCase {
    private var folder = URL(filePath: "/")

    override func setUpWithError() throws {
        continueAfterFailure = false
        let path = ProcessInfo.processInfo.environment["SYNC_FOLDER"]
        folder = URL(filePath: try XCTUnwrap(path ?? skip()))
    }

    @MainActor
    func testOwner() throws {
        let app = launch()
        app.buttons["Add your names"].tap()
        for (field, name) in [("person-1", "An"), ("person-2", "Binh")] {
            app.textFields[field].tap()
            app.textFields[field].typeText(name)
        }
        app.buttons["Done"].firstMatch.tap()
        add("85", category: "lunch", in: app)
        open("settings", in: app)
        app.buttons["Sharing"].tap()
        app.buttons["Invite Binh"].tap()
        waitForSync(in: app)
        try signal("invited")
        try wait(for: "joined")

        setOffline(true, in: app)
        open("expenses", in: app)
        edit("85", amount: "95", memo: "Noodles", in: app)
        try signal("owner-edited")
        try wait(for: "partner-edited")
        open("settings", in: app)
        setOffline(false, in: app)
        try checkResult(in: app)
        try signal("owner-checked")
        try wait(for: "partner-checked")

        row("40", in: app).tap()
        app.buttons["Delete expense"].tap()
        XCTAssertTrue(row("40", in: app).waitForNonExistence(timeout: 10))
        try signal("owner-deleted")
        try wait(for: "partner-saw-delete")
    }

    @MainActor
    func testPartner() throws {
        let app = launch()
        try wait(for: "invited")
        open("settings", in: app)
        app.buttons["Sharing"].tap()
        app.buttons["Open the invitation"].tap()
        app.alerts.buttons["Join"].tap()
        waitForSync(in: app)
        open("expenses", in: app)
        XCTAssertTrue(row("85", in: app).waitForExistence(timeout: 30))
        open("settings", in: app)
        setOffline(true, in: app)
        try signal("joined")
        try wait(for: "owner-edited")

        open("expenses", in: app)
        edit("85", amount: "70", memo: nil, in: app)
        open("entry", in: app)
        XCTAssertEqual(app.buttons["person"].label, "Binh")
        add("40", category: "dinner", in: app)
        try signal("partner-edited")
        open("settings", in: app)
        setOffline(false, in: app)
        try checkResult(in: app)
        try signal("partner-checked")
        try wait(for: "owner-checked")

        try wait(for: "owner-deleted")
        XCTAssertTrue(row("40", in: app).waitForNonExistence(timeout: 30))
        XCTAssertTrue(row("70", in: app).exists)
        try signal("partner-saw-delete")
    }

    private func skip() throws -> String? {
        throw XCTSkip("Run scripts/test-two-phones.sh")
    }

    @MainActor
    private func launch() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-simulated-cloud", folder.appending(path: "cloud").path]
        app.launch()
        XCTAssertTrue(app.textFields["amount"].waitForExistence(timeout: 30))
        return app
    }

    @MainActor
    private func checkResult(in app: XCUIApplication) throws {
        waitForSync(in: app)
        open("expenses", in: app)
        XCTAssertTrue(row("70", in: app).waitForExistence(timeout: 30))
        XCTAssertTrue(row("40", in: app).waitForExistence(timeout: 30))
        let merged = NSPredicate(format: "label CONTAINS 'Noodles'")
        expectation(for: merged, evaluatedWith: row("70", in: app))
        waitForExpectations(timeout: 30)
        XCTAssertFalse(row("85", in: app).exists)
        XCTAssertFalse(row("95", in: app).exists)
    }

    @MainActor
    private func open(_ screen: String, in app: XCUIApplication) {
        let titles = ["entry": "Add", "expenses": "Expenses", "settings": "Settings"]
        let button = app.buttons["keyboard-\(screen)"]
        if button.exists {
            button.tap()
        } else {
            app.tabBars.buttons[titles[screen] ?? screen].tap()
        }
    }

    @MainActor
    private func add(_ amount: String, category: String, in app: XCUIApplication) {
        let field = app.textFields["amount"]
        XCTAssertTrue(field.waitForExistence(timeout: 10))
        field.tap()
        field.typeText(amount)
        XCTAssertEqual(field.value as? String, amount)
        app.buttons["category-\(category)"].tap()
        XCTAssertTrue(app.buttons["Undo"].waitForExistence(timeout: 10))
    }

    @MainActor
    private func edit(_ thousands: String, amount: String, memo: String?, in app: XCUIApplication) {
        row(thousands, in: app).tap()
        let field = app.textFields["Amount"]
        XCTAssertTrue(field.waitForExistence(timeout: 10))
        field.coordinate(withNormalizedOffset: CGVector(dx: 0.95, dy: 0.5)).tap()
        field.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 4) + amount)
        XCTAssertEqual(field.value as? String, amount)
        if let memo {
            let memoField = app.descendants(matching: .any).matching(NSPredicate(format: "placeholderValue == 'Memo'")).firstMatch
            memoField.tap()
            memoField.typeText(memo)
        }
        app.navigationBars.buttons["Save"].tap()
        XCTAssertTrue(row(amount, in: app).waitForExistence(timeout: 10))
    }

    @MainActor
    private func row(_ thousands: String, in app: XCUIApplication) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label MATCHES %@", "(?s).*\\b\(thousands)[.,]000.*")).firstMatch
    }

    @MainActor
    private func setOffline(_ isOffline: Bool, in app: XCUIApplication) {
        let toggle = app.switches["No network"]
        XCTAssertTrue(toggle.waitForExistence(timeout: 10))
        toggle.switches.firstMatch.tap()
        XCTAssertEqual(toggle.value as? String, isOffline ? "1" : "0")
    }

    @MainActor
    private func waitForSync(in app: XCUIApplication) {
        let done = app.descendants(matching: .any).matching(identifier: "sync-done").firstMatch
        XCTAssertTrue(done.waitForExistence(timeout: 60))
    }

    private func signal(_ name: String) throws {
        try Data().write(to: folder.appending(path: name))
    }

    private func wait(for name: String) throws {
        let path = folder.appending(path: name).path
        let arrived = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in FileManager.default.fileExists(atPath: path) }, object: nil)
        XCTAssertEqual(XCTWaiter().wait(for: [arrived], timeout: 180), .completed, "The other phone did not reach \(name)")
    }
}
