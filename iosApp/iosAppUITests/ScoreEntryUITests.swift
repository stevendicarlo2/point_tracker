import XCTest

final class ScoreEntryUITests: XCTestCase {

    @MainActor
    func testNextMovesFocusAcrossThenToANewRoundWithoutDismissingKeyboard() throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        // Must match PointTrackerApp.uiTestingArgument: the app starts empty and persists nothing.
        app.launchArguments.append("-ui-testing")
        app.launch()
        XCTAssertTrue(app.staticTexts["No Games"].waitForExistence(timeout: 5), "UI tests start with empty data")

        let gameName = "Hearts"
        app.buttons["Add Game"].tap()
        app.alerts.textFields.firstMatch.typeText(gameName)
        app.alerts.buttons["Add"].tap()
        XCTAssertTrue(app.buttons["New Match"].waitForExistence(timeout: 5))

        app.buttons["New Match"].tap()
        let nameField = app.textFields["New player"]
        nameField.tap()
        nameField.typeText("Ada\n")
        nameField.typeText("Grace")
        app.buttons["Add"].tap()
        XCTAssertNotEqual(nameField.value as? String, "Grace", "Tapping Add clears the name field")
        XCTAssertTrue(app.buttons["Reorder Grace"].exists, "Grace was added")
        app.buttons["Start"].tap()

        let first = app.textFields["score-0-0"]
        XCTAssertTrue(first.waitForExistence(timeout: 5))
        first.tap()
        XCTAssertTrue(app.keyboards.element.waitForExistence(timeout: 5))

        let next = app.buttons["next-cell"]
        app.typeText("5")
        next.tap()
        assertFocused(app.textFields["score-0-1"])

        app.buttons["toggle-sign"].tap()
        app.typeText("3")
        next.tap()
        let nextRound = app.textFields["score-1-0"]
        XCTAssertTrue(nextRound.waitForExistence(timeout: 5), "Leaving the last cell adds a round")
        assertFocused(nextRound)

        app.typeText("007")
        next.tap()
        assertFocused(app.textFields["score-1-1"])
        XCTAssertTrue(app.keyboards.element.exists)

        XCTAssertEqual(app.textFields["score-0-0"].value as? String, "5")
        XCTAssertEqual(app.textFields["score-0-1"].value as? String, "-3")
        XCTAssertEqual(app.textFields["score-1-0"].value as? String, "7", "Leaving a cell shows the normalized score")
        XCTAssertTrue(app.staticTexts["12"].exists, "Ada's total")

        app.buttons["add-round-entry"].tap()
        XCTAssertTrue(app.textFields["score-2-0"].waitForExistence(timeout: 5), "The keyboard bar adds a round")
        assertFocused(app.textFields["score-1-1"])

        app.buttons["done-entry"].tap()
        XCTAssertTrue(app.buttons["add-round-grid"].waitForExistence(timeout: 5), "Add Round returns under the totals")
        XCTAssertFalse(app.keyboards.element.exists)
    }

    @MainActor
    private func assertFocused(_ field: XCUIElement, file: StaticString = #filePath, line: UInt = #line) {
        let focused = NSPredicate(format: "hasKeyboardFocus == true")
        let expectation = XCTNSPredicateExpectation(predicate: focused, object: field)
        XCTAssertEqual(XCTWaiter().wait(for: [expectation], timeout: 3), .completed, "\(field) should have focus", file: file, line: line)
    }
}
