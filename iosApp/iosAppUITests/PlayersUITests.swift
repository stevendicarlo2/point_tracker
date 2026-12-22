import XCTest

final class PlayersUITests: XCTestCase {

    private var app: XCUIApplication!

    @MainActor
    override func setUp() async throws {
        continueAfterFailure = false
        app = XCUIApplication()
        // Must match PointTrackerApp.uiTestingArgument: the app starts empty and persists nothing.
        app.launchArguments.append("-ui-testing")
        app.launch()
        app.buttons["Add Game"].tap()
        app.alerts.textFields.firstMatch.typeText("Hearts")
        app.alerts.buttons["Add"].tap()
        app.staticTexts["Hearts"].tap()
    }

    @MainActor
    func testPlayersTabListsTheMostPlayedFirstAndIsHiddenDuringAMatch() throws {
        startMatch(with: ["Grace", "Linus"])
        XCTAssertFalse(app.tabBars.buttons["Players"].isHittable, "No tab bar over the score grid")
        app.navigationBars.buttons.element(boundBy: 0).tap()
        startMatch(with: ["Ada", "Linus"])
        app.navigationBars.buttons.element(boundBy: 0).tap()

        app.tabBars.buttons["Players"].tap()

        let rows = ["Linus", "Ada", "Grace"].map { app.descendants(matching: .any)["color-\($0)"].firstMatch }
        XCTAssertTrue(rows[0].waitForExistence(timeout: 5))
        let order = rows.map(\.frame.minY)
        XCTAssertEqual(order, order.sorted(), "Most matches first, then alphabetical")
    }

    @MainActor
    private func startMatch(with names: [String]) {
        app.buttons["New Match"].tap()
        let nameField = app.textFields["New player"]
        nameField.tap()
        for name in names {
            nameField.typeText(name + "\n")
        }
        app.buttons["Start"].tap()
        XCTAssertTrue(app.textFields["score-0-0"].waitForExistence(timeout: 5))
    }
}
