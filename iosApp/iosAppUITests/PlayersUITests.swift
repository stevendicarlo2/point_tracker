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
        XCTAssertTrue(app.tabBars.buttons["Players"].isHittable, "The tab bar is back when the match list appears")
        startMatch(with: ["Ada", "Linus"], existing: ["Linus"])
        let edge = app.coordinate(withNormalizedOffset: CGVector(dx: 0.005, dy: 0.5))
        let right = app.coordinate(withNormalizedOffset: CGVector(dx: 0.8, dy: 0.5))
        edge.press(forDuration: 0.05, thenDragTo: right)
        XCTAssertTrue(app.tabBars.buttons["Players"].isHittable, "An edge swipe also restores the tab bar")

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
        let deletePlayer = app.alerts["Delete Player?"]
        deletePlayer.buttons["Cancel"].tap()
        XCTAssertTrue(app.buttons["rename-Linus"].exists)
        app.buttons["rename-Linus"].swipeLeft()
        app.buttons["Delete"].tap()
        deletePlayer.buttons["Delete"].tap()
        XCTAssertFalse(app.buttons["rename-Linus"].exists)
        app.buttons["Deleted Players (1)"].tap()
        XCTAssertTrue(app.buttons["restore-Linus"].waitForExistence(timeout: 5))

        app.tabBars.buttons["Games"].tap()
        app.buttons["New Match"].tap()
        XCTAssertTrue(app.buttons["Grace H"].waitForExistence(timeout: 5), "Renamed player is offered under the new name")
        XCTAssertFalse(app.buttons["Linus"].exists, "Deleted player isn't offered")
        app.buttons["Cancel"].tap()

        app.tabBars.buttons["Players"].tap()
        app.navigationBars.buttons["Add Player"].tap()
        app.alerts.textFields.firstMatch.typeText("grace h")
        app.alerts.buttons["Add"].tap()
        XCTAssertTrue(app.staticTexts["Grace H is already a player."].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["select-existing"].exists)
        app.navigationBars["Name Already Used"].buttons["Cancel"].tap()

        app.navigationBars.buttons["Add Player"].tap()
        app.alerts.textFields.firstMatch.typeText("Linus")
        app.alerts.buttons["Add"].tap()
        app.buttons["restore-existing"].tap()
        XCTAssertTrue(app.buttons["rename-Linus"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["Deleted Players (1)"].exists)
    }

    @MainActor
    func testPlayersCanBeAddedAndSearchedThenPickedForAMatch() throws {
        app.tabBars.buttons["Players"].tap()
        for name in ["Margaret", "Grace"] {
            app.navigationBars.buttons["Add Player"].tap()
            app.alerts.textFields.firstMatch.typeText(name)
            app.alerts.buttons["Add"].tap()
        }
        XCTAssertTrue(app.staticTexts["0 matches played"].waitForExistence(timeout: 5))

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
    func testEditModeCanDeleteTheLastPlayerAndExit() {
        app.tabBars.buttons["Players"].tap()
        app.navigationBars.buttons["Add Player"].tap()
        app.alerts.textFields.firstMatch.typeText("Ada")
        app.alerts.buttons["Add"].tap()
        app.navigationBars.buttons["Edit"].tap()

        revealDeleteInEditMode(for: app.buttons["rename-Ada"])
        let deletePlayer = app.alerts["Delete Player?"]
        deletePlayer.buttons["Cancel"].tap()
        XCTAssertTrue(app.buttons["rename-Ada"].exists)
        revealDeleteInEditMode(for: app.buttons["rename-Ada"])
        deletePlayer.buttons["Delete"].tap()
        XCTAssertFalse(app.buttons["rename-Ada"].exists)
        app.navigationBars.buttons["Done"].tap()
        app.buttons["Deleted Players (1)"].tap()
        XCTAssertTrue(app.buttons["restore-Ada"].isHittable)
    }

    @MainActor
    func testEditModeShowsDefaultColorOnlyAfterPickingACustomColor() {
        startMatch(with: ["Ada"])
        app.navigationBars.buttons.firstMatch.tap()
        app.tabBars.buttons["Players"].tap()

        let edit = app.navigationBars.buttons["Edit"]
        let done = app.navigationBars.buttons["Done"]
        edit.tap()
        XCTAssertFalse(app.buttons["Default Color"].exists)
        done.tap()

        chooseCustomColor(for: "Ada")

        edit.tap()
        let reset = app.buttons["Default Color"]
        XCTAssertTrue(reset.isHittable)
        reset.tap()
        XCTAssertTrue(reset.waitForNonExistence(timeout: 5))
    }

    @MainActor
    func testGameAndMatchDeletionRequireConfirmation() {
        startMatch(with: ["Ada"])
        app.navigationBars.buttons.firstMatch.tap()

        let match = app.buttons["match-1"]
        match.swipeLeft()
        app.buttons["Delete"].tap()
        let deleteMatch = app.alerts["Delete Match?"]
        deleteMatch.buttons["Cancel"].tap()
        XCTAssertTrue(match.exists)

        app.navigationBars.buttons["Edit"].tap()
        revealDeleteInEditMode(for: match)
        deleteMatch.buttons["Delete"].tap()
        XCTAssertTrue(app.staticTexts["No Matches"].waitForExistence(timeout: 5))
        app.navigationBars.buttons["Done"].tap()

        startMatch(with: ["Grace"])
        app.navigationBars.buttons.firstMatch.tap()
        app.navigationBars.buttons.firstMatch.tap()

        let game = app.buttons["game-1"]
        game.swipeLeft()
        app.buttons["Delete"].tap()
        let deleteGame = app.alerts["Delete Game?"]
        deleteGame.buttons["Cancel"].tap()
        XCTAssertTrue(game.exists)

        app.navigationBars.buttons["Edit"].tap()
        revealDeleteInEditMode(for: game)
        deleteGame.buttons["Delete"].tap()
        XCTAssertTrue(app.staticTexts["No Games"].waitForExistence(timeout: 5))
        app.navigationBars.buttons["Done"].tap()

        app.tabBars.buttons["Players"].tap()
        XCTAssertTrue(app.buttons["rename-Ada"].isHittable)
        XCTAssertTrue(app.buttons["rename-Grace"].isHittable)
    }

    @MainActor
    func testCustomColorCanBeResetBySwipingRight() {
        startMatch(with: ["Ada"])
        app.navigationBars.buttons.firstMatch.tap()
        app.tabBars.buttons["Players"].tap()
        chooseCustomColor(for: "Ada")

        let row = app.buttons["rename-Ada"]
        let start = row.coordinate(withNormalizedOffset: CGVector(dx: 0.25, dy: 0.5))
        let end = row.coordinate(withNormalizedOffset: CGVector(dx: 0.75, dy: 0.5))
        start.press(forDuration: 0.05, thenDragTo: end)
        let reset = app.buttons["Default Color"]
        XCTAssertTrue(reset.waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["Delete"].isHittable)
        reset.tap()

        app.navigationBars.buttons["Edit"].tap()
        XCTAssertFalse(reset.exists, "The swipe action restored the default color")
    }

    @MainActor
    private func chooseCustomColor(for name: String) {
        app.descendants(matching: .any)["color-\(name)"].firstMatch.tap()
        app.buttons["Grid"].tap()
        app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS[c] 'pink'")).firstMatch.tap()
        app.buttons.matching(NSPredicate(format: "label ==[c] 'Close'")).firstMatch.tap()
    }

    @MainActor
    private func revealDeleteInEditMode(for row: XCUIElement) {
        // SwiftUI merges the system minus control into the row's accessibility element.
        row.coordinate(withNormalizedOffset: CGVector(dx: 0.08, dy: 0.5)).tap()
        app.buttons["Delete"].tap()
    }

    @MainActor
    /// Types each name, choosing the saved player for any name in `existing`.
    private func startMatch(with names: [String], existing: Set<String> = []) {
        app.buttons["New Match"].tap()
        let nameField = app.textFields["New player"]
        for name in names {
            nameField.tap()
            nameField.typeText(name + "\n")
            if existing.contains(name) {
                app.buttons["select-existing"].tap()
                XCTAssertTrue(app.buttons["select-existing"].waitForNonExistence(timeout: 5))
            }
        }
        app.buttons["Start"].tap()
        XCTAssertTrue(app.textFields["score-0-0"].waitForExistence(timeout: 5))
    }
}
