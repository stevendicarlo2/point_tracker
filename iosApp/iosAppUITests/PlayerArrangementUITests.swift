import XCTest

final class PlayerArrangementUITests: XCTestCase {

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
    func testSelectingPreviousPlayersKeepsThatListStill() throws {
        let names = (1...20).map { String(format: "Player %02d", $0) }
        startMatch(typing: names)
        app.navigationBars.buttons.element(boundBy: 0).tap()

        app.buttons["New Match"].tap()
        let target = app.buttons["Player 05"]
        XCTAssertTrue(target.waitForExistence(timeout: 5))
        let originalY = target.frame.minY

        for name in ["Player 05", "Player 06", "Player 07", "Player 08"] {
            app.buttons[name].tap()
        }
        sleep(1)
        XCTAssertEqual(target.frame.minY, originalY, accuracy: 1, "Selecting players must not move the list")

        app.buttons["Player 06"].tap()
        sleep(1)
        XCTAssertEqual(target.frame.minY, originalY, accuracy: 1, "Deselecting players must not move the list")
    }

    @MainActor
    func testWhenEverythingFitsThePlayerListIsPinnedToTheBottomAndStaysStill() throws {
        startMatch(typing: ["Ada", "Grace", "Linus"])
        app.navigationBars.buttons.element(boundBy: 0).tap()

        app.buttons["New Match"].tap()
        let last = app.buttons["Linus"]
        XCTAssertTrue(last.waitForExistence(timeout: 5))
        sleep(1)
        let originalY = last.frame.minY
        XCTAssertGreaterThan(last.frame.maxY, app.windows.firstMatch.frame.height - 120, "List sits at the bottom")

        for name in ["Ada", "Grace", "Linus", "Grace"] {
            app.buttons[name].tap()
            sleep(1)
            XCTAssertEqual(last.frame.minY, originalY, accuracy: 1, "Toggling \(name) must not move the list")
        }
    }

    @MainActor
    func testSelectedPlayersCanBeReorderedBeforeStarting() throws {
        app.buttons["New Match"].tap()
        addPlayers(["Ada", "Grace", "Linus"])

        let handle = app.buttons["Reorder Linus"]
        XCTAssertTrue(handle.exists, "Selected players show reorder handles")
        handle.press(forDuration: 0.5, thenDragTo: app.buttons["Reorder Ada"])
        app.buttons["Start"].tap()

        XCTAssertTrue(app.textFields["score-0-0"].waitForExistence(timeout: 5))
        XCTAssertEqual(headerOrder(), ["Linus", "Ada", "Grace"])
    }

    @MainActor
    func testDraggingAHeaderMovesTheWholeColumn() throws {
        app.buttons["New Match"].tap()
        addPlayers(["Ada", "Grace", "Linus"])
        app.buttons["Start"].tap()
        enterRound(["1", "2", "3"])

        app.staticTexts["header-Ada"].press(forDuration: 0.6, thenDragTo: app.staticTexts["header-Linus"])

        XCTAssertEqual(headerOrder(), ["Grace", "Linus", "Ada"])
        XCTAssertEqual(app.textFields["score-0-0"].value as? String, "2")
        XCTAssertEqual(app.textFields["score-0-2"].value as? String, "1")
    }

    @MainActor
    func testDraggingPastTheLastColumnRemovesAPlayerAfterConfirmation() throws {
        startMatch(typing: ["Ada", "Grace", "Linus"])
        enterRound(["1", "2", "3"])
        let confirmation = app.alerts["Remove Player?"]

        app.staticTexts["header-Ada"].press(forDuration: 0.6, thenDragTo: app.staticTexts["header-Linus"])
        XCTAssertEqual(headerOrder(), ["Grace", "Linus", "Ada"])
        XCTAssertFalse(confirmation.exists, "Reaching the last column only moves the player")

        dragPastLastColumn("Grace")
        XCTAssertTrue(confirmation.waitForExistence(timeout: 5))
        confirmation.buttons["Cancel"].tap()
        XCTAssertEqual(headerOrder(), ["Linus", "Ada", "Grace"])
        XCTAssertEqual(app.textFields["score-0-2"].value as? String, "2")

        dragPastLastColumn("Grace")
        XCTAssertTrue(confirmation.waitForExistence(timeout: 5))
        confirmation.buttons["Remove"].tap()
        XCTAssertTrue(app.staticTexts["header-Grace"].waitForNonExistence(timeout: 5))
        XCTAssertEqual(headerOrder(), ["Linus", "Ada"])
        XCTAssertEqual(app.textFields["score-0-0"].value as? String, "3")
        XCTAssertEqual(app.textFields["score-0-1"].value as? String, "1")
        XCTAssertFalse(app.textFields["score-0-2"].exists)
    }

    @MainActor
    func testAddingAPlayerMidMatchAddsABlankColumn() throws {
        startMatch(typing: ["Ada", "Grace"])
        enterRound(["4", "5"])

        app.buttons["Add Player"].tap()
        let nameField = app.textFields["New player"]
        nameField.tap()
        nameField.typeText("Ada\n")
        XCTAssertTrue(app.staticTexts["Ada is already in this match."].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["select-existing"].exists)
        XCTAssertFalse(app.buttons["Add new player as “Ada”"].exists, "Name actions wait for a usable name")
        replaceConflictName(with: "Margaret")
        app.buttons["Add new player as “Margaret”"].tap()

        XCTAssertTrue(app.staticTexts["header-Margaret"].waitForExistence(timeout: 5))
        XCTAssertEqual(headerOrder(), ["Ada", "Grace", "Margaret"])
        XCTAssertEqual(app.textFields["score-0-2"].value as? String, "")
        XCTAssertEqual(app.textFields["score-0-0"].value as? String, "4")
    }

    @MainActor
    func testTypingASavedNameAsksWhetherToUseThatPlayerOrRenameOne() throws {
        startMatch(typing: ["Ada", "Grace"])
        app.navigationBars.buttons.firstMatch.tap()
        app.buttons["New Match"].tap()

        addPlayers(["ada"])
        let addAda = app.buttons["select-existing"]
        XCTAssertTrue(addAda.waitForExistence(timeout: 5))
        app.navigationBars["Name Already Used"].buttons["Cancel"].tap()
        XCTAssertTrue(addAda.waitForNonExistence(timeout: 5))
        XCTAssertEqual(app.textFields["New player"].value as? String, "ada", "Canceling keeps what was typed")
        app.textFields["New player"].typeText("\n")
        addAda.tap()

        app.textFields["New player"].tap()
        app.textFields["New player"].typeText("Grace\n")
        XCTAssertTrue(app.buttons["select-existing"].waitForExistence(timeout: 5))
        replaceConflictName(with: "Grace H")
        app.buttons["Rename existing Grace to “Grace H”"].tap()
        app.buttons["Start"].tap()

        XCTAssertTrue(app.staticTexts["header-Grace"].waitForExistence(timeout: 5))
        XCTAssertEqual(headerOrder(), ["Ada", "Grace"])
        app.navigationBars.buttons.firstMatch.tap()
        app.tabBars.buttons["Players"].tap()
        XCTAssertTrue(app.buttons["rename-Grace H"].waitForExistence(timeout: 5), "The earlier Grace was renamed")
        XCTAssertTrue(app.buttons["rename-Grace"].exists)
    }

    @MainActor
    func testMidMatchPickerSearchesAndSuggestsPreviousPlayers() {
        startMatch(typing: ["Margaret", "Grace", "Linus"])
        app.navigationBars.buttons.firstMatch.tap()
        startMatch(typing: ["Ada"])

        app.buttons["Add Player"].tap()
        let search = app.textFields["Search players"]
        search.tap()
        search.typeText("in")
        XCTAssertTrue(app.buttons["Linus"].isHittable)
        XCTAssertFalse(app.buttons["Grace"].exists)
        app.buttons["Linus"].tap()
        XCTAssertTrue(app.staticTexts["header-Linus"].waitForExistence(timeout: 5))

        app.buttons["Add Player"].tap()
        XCTAssertFalse(app.buttons["Linus"].exists, "A player already in the match isn't offered")
        let name = app.textFields["New player"]
        name.tap()
        name.typeText("AR")
        let suggestion = app.buttons["suggestion-Margaret"]
        XCTAssertTrue(suggestion.waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["suggestion-Grace"].exists)
        suggestion.tap()
        XCTAssertTrue(app.staticTexts["header-Margaret"].waitForExistence(timeout: 5))
        XCTAssertEqual(headerOrder(), ["Ada", "Linus", "Margaret"])
    }

    @MainActor
    func testNameEntryKeepsTheKeyboardUpForSuccessivePlayers() {
        app.buttons["New Match"].tap()
        let nameField = app.textFields["New player"]
        let keyboard = app.keyboards.firstMatch
        nameField.tap()
        nameField.typeText("Ada")
        let done = keyboard.buttons.matching(NSPredicate(format: "label ==[c] 'Done'")).firstMatch
        XCTAssertTrue(done.waitForExistence(timeout: 5))
        if done.isHittable {
            done.tap()
        } else {
            nameField.typeText("\n")
        }
        XCTAssertTrue(keyboard.exists)
        XCTAssertTrue(app.buttons["remove-Ada"].exists)

        nameField.typeText("Grace")
        app.buttons["Add"].tap()
        XCTAssertTrue(keyboard.exists)
        XCTAssertTrue(app.buttons["remove-Grace"].exists)

        nameField.typeText("\n")
        XCTAssertTrue(keyboard.waitForNonExistence(timeout: 5))
    }

    @MainActor
    func testTypingPartOfANameSuggestsPreviousPlayers() throws {
        startMatch(typing: ["Margaret", "Grace"])
        app.navigationBars.buttons.firstMatch.tap()

        app.buttons["New Match"].tap()
        let nameField = app.textFields["New player"]
        nameField.tap()
        nameField.typeText("ar")
        let margaret = app.buttons["suggestion-Margaret"]
        XCTAssertTrue(margaret.waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["suggestion-Grace"].exists, "Only names containing the text")

        margaret.tap()
        XCTAssertEqual(nameField.value as? String, "New player", "The field clears")
        XCTAssertFalse(margaret.exists, "A selected player isn't suggested")
        nameField.typeText("gr")
        app.buttons["suggestion-Grace"].tap()
        app.buttons["remove-Grace"].tap()
        XCTAssertFalse(app.buttons["remove-Grace"].exists, "The × takes Grace out of the match")
        app.buttons["Start"].tap()
        XCTAssertTrue(app.staticTexts["header-Margaret"].waitForExistence(timeout: 5))
        XCTAssertEqual(headerOrder(), ["Margaret"])
    }

    @MainActor
    func testNewMatchSheetRequiresExplicitCancel() {
        app.buttons["New Match"].tap()
        let title = app.navigationBars["New Match"]
        let top = title.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.1))
        let bottom = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.85))
        top.press(forDuration: 0.05, thenDragTo: bottom)
        XCTAssertTrue(title.exists)
        app.buttons["Cancel"].tap()
        XCTAssertTrue(app.buttons["New Match"].waitForExistence(timeout: 5))
    }

    @MainActor
    func testRematchRequiresConfirmationAndOpensAnEmptyGrid() {
        startMatch(typing: ["Ada", "Grace"])
        enterRound(["4", "5"])

        let rematch = app.buttons["New Match with Same Players"]
        rematch.tap()
        let confirmation = app.alerts["Start a New Match?"]
        confirmation.buttons["Cancel"].tap()
        XCTAssertEqual(app.textFields["score-0-0"].value as? String, "4")

        rematch.tap()
        confirmation.buttons["Start New Match"].tap()
        XCTAssertTrue(app.textFields["score-0-1"].waitForExistence(timeout: 5))
        XCTAssertEqual(headerOrder(), ["Ada", "Grace"])
        XCTAssertEqual(app.textFields["score-0-0"].value as? String, "")
        XCTAssertEqual(app.textFields["score-0-1"].value as? String, "")
        XCTAssertFalse(app.textFields["score-1-0"].exists)
        app.navigationBars.buttons.firstMatch.tap()
        XCTAssertTrue(app.buttons["New Match"].waitForExistence(timeout: 5), "Back opens match history")
    }

    // MARK: - Helpers

    @MainActor
    private func startMatch(typing names: [String]) {
        app.buttons["New Match"].tap()
        addPlayers(names)
        app.buttons["Start"].tap()
        XCTAssertTrue(app.textFields["score-0-0"].waitForExistence(timeout: 5))
    }

    @MainActor
    private func replaceConflictName(with name: String) {
        let field = app.textFields["conflict-new-name"]
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.tap()
        field.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 12) + name)
    }

    @MainActor
    private func addPlayers(_ names: [String]) {
        let nameField = app.textFields["New player"]
        nameField.tap()
        for name in names {
            nameField.typeText(name + "\n")
        }
    }

    /// Types one score per player into the first round using the keyboard bar's Next key, then dismisses the keyboard.
    @MainActor
    private func enterRound(_ scores: [String]) {
        app.textFields["score-0-0"].tap()
        for score in scores {
            app.typeText(score)
            app.buttons["next-cell"].tap()
        }
        app.buttons["done-entry"].tap()
    }

    /// Carries a column to the grid's trailing edge and holds it there while the grid scrolls to the trash column.
    @MainActor
    private func dragPastLastColumn(_ name: String) {
        let header = app.staticTexts["header-\(name)"]
        let edge = app.coordinate(withNormalizedOffset: .zero)
            .withOffset(CGVector(dx: app.frame.width - 12, dy: header.frame.midY))
        header.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
            .press(forDuration: 0.6, thenDragTo: edge, withVelocity: .default, thenHoldForDuration: 1.5)
    }

    @MainActor
    private func headerOrder() -> [String] {
        app.staticTexts.matching(NSPredicate(format: "identifier BEGINSWITH 'header-'")).allElementsBoundByIndex
            .sorted { $0.frame.minX < $1.frame.minX }
            .map { String($0.identifier.dropFirst("header-".count)) }
    }
}
