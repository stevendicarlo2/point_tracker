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
        XCTAssertTrue(app.buttons["New Match"].waitForExistence(timeout: 5))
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
    func testRenamingKeepsHistoryAndDeletedPlayersCanBeRestored() throws {
        startMatch(with: ["Grace", "Linus"])
        app.navigationBars.buttons.element(boundBy: 0).tap()
        app.tabBars.buttons["Players"].tap()

        app.buttons["rename-Grace"].tap()
        let nameField = app.alerts.textFields.firstMatch
        nameField.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 10) + "Grace H")
        app.alerts.buttons["Save"].tap()
        XCTAssertTrue(app.buttons["rename-Grace H"].waitForExistence(timeout: 5))

        app.buttons["rename-Linus"].swipeLeft()
        app.buttons["Delete"].tap()
        XCTAssertFalse(app.buttons["rename-Linus"].exists)
        app.buttons["Deleted Players (1)"].tap()
        XCTAssertTrue(app.buttons["restore-Linus"].waitForExistence(timeout: 5))

        app.tabBars.buttons["Games"].tap()
        app.buttons["New Match"].tap()
        XCTAssertTrue(app.buttons["Grace H"].waitForExistence(timeout: 5), "Renamed player is offered under the new name")
        XCTAssertFalse(app.buttons["Linus"].exists, "Deleted player isn't offered")
        app.buttons["Cancel"].tap()

        app.tabBars.buttons["Players"].tap()
        app.buttons["restore-Linus"].tap()
        XCTAssertTrue(app.buttons["rename-Linus"].waitForExistence(timeout: 5))
    }

    @MainActor
    func testPlayersCanBeAddedAndSearchedThenPickedForAMatch() throws {
        app.tabBars.buttons["Players"].tap()
        for name in ["Margaret", "Grace"] {
            app.navigationBars.buttons["Add Player"].tap()
            app.alerts.textFields.firstMatch.typeText(name)
            app.alerts.buttons["Add"].tap()
        }
        XCTAssertTrue(app.staticTexts["0 matches"].waitForExistence(timeout: 5))

        let search = app.searchFields["Search players"]
        search.tap()
        search.typeText("gar")
        XCTAssertTrue(app.descendants(matching: .any)["color-Margaret"].firstMatch.exists)
        XCTAssertFalse(app.descendants(matching: .any)["color-Grace"].firstMatch.exists, "Only names containing the text")

        app.tabBars.buttons["Games"].tap()
        app.buttons["New Match"].tap()
        let allPlayersSearch = app.textFields["Search players"]
        allPlayersSearch.tap()
        allPlayersSearch.typeText("ac")
        XCTAssertFalse(app.buttons["Margaret"].exists)
        app.buttons["Grace"].tap()
        app.buttons["Start"].tap()
        XCTAssertTrue(app.staticTexts["header-Grace"].waitForExistence(timeout: 5))
    }

    @MainActor
    func testPlayerNameDialogCanSubmitOrCancel() {
        app.tabBars.buttons["Players"].tap()
        let addPlayer = app.navigationBars.buttons["Add Player"]
        let alert = app.alerts["Add Player"]

        addPlayer.tap()
        alert.textFields.firstMatch.typeText("Ada")
        alert.textFields.firstMatch.typeText("\n")
        XCTAssertTrue(app.buttons["rename-Ada"].waitForExistence(timeout: 5))

        addPlayer.tap()
        alert.textFields.firstMatch.typeText("Grace")
        alert.buttons["Cancel"].tap()
        XCTAssertFalse(app.buttons["rename-Grace"].exists)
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
