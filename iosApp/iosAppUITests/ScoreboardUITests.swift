import XCTest

final class ScoreboardUITests: XCTestCase {

    private var app: XCUIApplication!

    @MainActor
    override func setUp() async throws {
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .portrait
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
    override func tearDown() async throws {
        XCUIDevice.shared.orientation = .portrait
    }

    @MainActor
    func testLandscapeShowsTotalsOnlyFromHighestToLowest() throws {
        startMatch(with: ["Ada", "Grace", "Linus"])
        enterScores(["3", "8", "5"])

        XCUIDevice.shared.orientation = .landscapeLeft

        let grace = app.otherElements["standing-Grace"]
        XCTAssertTrue(grace.waitForExistence(timeout: 5))
        XCTAssertEqual(app.textFields.count, 0, "The display has no score entry")
        let frames = ["Grace", "Linus", "Ada"].map { app.otherElements["standing-\($0)"].frame }
        for (earlier, later) in zip(frames, frames.dropFirst()) {
            let readsFirst = earlier.minY < later.minY - 1 || (abs(earlier.minY - later.minY) <= 1 && earlier.minX < later.minX)
            XCTAssertTrue(readsFirst, "Tiles read left to right, top to bottom, from highest total")
        }
        XCTAssertEqual(grace.label, "Grace, 8 points, last played round 1, leading")

        XCUIDevice.shared.orientation = .portrait
        XCTAssertTrue(app.textFields["score-0-0"].waitForExistence(timeout: 5), "Portrait returns to the grid")
    }

    @MainActor
    func testTheDisplayCanBeLimitedToEarlierRoundsAndCountsOnlyScoredRounds() throws {
        startMatch(with: ["Ada", "Grace", "Linus"])
        // Round 2: Grace is left blank (didn't play); Linus scores an explicit 0 (played).
        enterScores(["3", "8", "5", "10", "", "0"])

        XCUIDevice.shared.orientation = .landscapeLeft

        let ada = app.otherElements["standing-Ada"]
        XCTAssertTrue(ada.waitForExistence(timeout: 5))
        XCTAssertEqual(ada.label, "Ada, 13 points, last played round 2, leading")
        XCTAssertEqual(app.otherElements["standing-Grace"].label, "Grace, 8 points, last played round 1")
        XCTAssertEqual(app.otherElements["standing-Linus"].label, "Linus, 5 points, last played round 2")

        // Three rounds (Next after the last cell added an empty one): the dial offers 1, 2, Total. Turn it two
        // options downwards, around the curve towards the bottom edge.
        let dial = app.descendants(matching: .any)["round-dial"]
        XCTAssertEqual(dial.value as? String, "Total")
        dial.point(atDegrees: 39, track: 0.7).tap()
        sleep(1)
        XCTAssertEqual(dial.value as? String, "2", "Tapping the label next to the marker selects it")
        dial.point(atDegrees: 70).press(forDuration: 0.1, thenDragTo: dial.point(atDegrees: 28))
        sleep(1)
        XCTAssertEqual(dial.value as? String, "1")

        XCTAssertEqual(app.otherElements["standing-Grace"].label, "Grace, 8 points, last played round 1, leading")
        XCTAssertEqual(ada.label, "Ada, 3 points, last played round 1")
        XCTAssertLessThan(app.otherElements["standing-Grace"].frame.minX, ada.frame.minX, "Grace leads after round 1")

        XCUIDevice.shared.orientation = .portrait
        XCTAssertTrue(app.textFields["score-0-0"].waitForExistence(timeout: 5))
        app.buttons["add-round-grid"].tap()
        XCUIDevice.shared.orientation = .landscapeLeft
        XCTAssertTrue(dial.waitForExistence(timeout: 5))
        XCTAssertEqual(dial.value as? String, "1", "Kept after turning back, and adding an empty round isn't a score change")

        XCUIDevice.shared.orientation = .portrait
        let cell = app.textFields["score-1-1"]
        XCTAssertTrue(cell.waitForExistence(timeout: 5))
        cell.tap()
        app.typeText("4")
        app.buttons["done-entry"].tap()
        XCUIDevice.shared.orientation = .landscapeLeft
        XCTAssertTrue(dial.waitForExistence(timeout: 5))
        XCTAssertEqual(dial.value as? String, "Total", "Changing a score resets to Total")
    }

    @MainActor
    func testOnlyEmptyRoundsCanBeDeletedFromTheRoundNumber() throws {
        startMatch(with: ["Ada", "Grace"])
        // Round 1: Ada 4. Next after the last cell adds round 2, left empty. Round 3: Grace an explicit 0.
        enterScores(["4", ""])
        app.buttons["add-round-grid"].tap()
        let lastCell = app.textFields["score-2-1"]
        XCTAssertTrue(lastCell.waitForExistence(timeout: 5))
        lastCell.tap()
        app.typeText("0")
        app.buttons["done-entry"].tap()

        let deleteButton = app.buttons["Delete Round"]
        for scored in ["1", "3"] {
            app.staticTexts["round-label-\(scored)"].press(forDuration: 1)
            XCTAssertFalse(deleteButton.waitForExistence(timeout: 1), "Round \(scored) has a score, so no menu")
        }

        app.staticTexts["round-label-2"].press(forDuration: 1)
        XCTAssertTrue(deleteButton.waitForExistence(timeout: 2))
        deleteButton.tap()

        XCTAssertTrue(app.staticTexts["round-label-3"].waitForNonExistence(timeout: 2))
        XCTAssertEqual(app.textFields["score-1-1"].value as? String, "0", "Round 3 moved up to round 2")
        XCTAssertEqual(app.textFields["score-0-0"].value as? String, "4")
    }

    @MainActor
    func testWideMatchesScrollSidewaysWithHeadersAboveTheirColumns() throws {
        let names = ["Ada", "Grace", "Linus", "Margaret", "Alan", "Barbara", "Edsger"]
        startMatch(with: names)

        let lastCell = app.textFields["score-0-6"]
        XCTAssertFalse(lastCell.isHittable, "Seven columns don't fit, so the last starts off screen")

        app.textFields["score-0-0"].tap()
        for _ in names.dropLast() {
            app.typeText("1")
            app.buttons["next-cell"].tap()
        }
        sleep(1)

        XCTAssertTrue(lastCell.isHittable, "Moving focus scrolls the focused column into view")
        let header = app.staticTexts["header-Edsger"]
        XCTAssertTrue(header.isHittable)
        XCTAssertEqual(header.frame.midX, lastCell.frame.midX, accuracy: 1, "Header stays above its column")
    }

    @MainActor
    func testDraggingAColumnToTheEdgeScrollsTheGrid() throws {
        startMatch(with: ["Ada", "Grace", "Linus", "Margaret", "Alan", "Barbara", "Edsger"])
        let ada = app.staticTexts["header-Ada"]
        XCTAssertFalse(app.staticTexts["header-Edsger"].isHittable, "Edsger starts off screen")

        let start = ada.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        let edge = app.coordinate(withNormalizedOffset: CGVector(dx: 0.97, dy: 0)).withOffset(CGVector(dx: 0, dy: ada.frame.midY))
        start.press(forDuration: 0.6, thenDragTo: edge, withVelocity: .default, thenHoldForDuration: 3)
        sleep(1)

        let edsger = app.staticTexts["header-Edsger"]
        XCTAssertTrue(edsger.isHittable, "Holding at the edge scrolled to the last columns")
        XCTAssertGreaterThan(ada.frame.minX, edsger.frame.minX, "Ada was carried past Edsger to the end")
    }

    @MainActor
    func testTotalsAndAddRoundFollowTheLastRow() throws {
        startMatch(with: ["Ada", "Grace"])
        let addRound = app.buttons["add-round-grid"]
        let totals = app.staticTexts["Σ"]
        let firstScore = app.textFields["score-0-0"]
        XCTAssertLessThan(totals.frame.minY - firstScore.frame.maxY, 44, "Totals sit just below a short grid")
        XCTAssertGreaterThan(addRound.frame.minY, totals.frame.minY)

        firstScore.tap()
        for _ in 0..<24 { app.buttons["add-round-entry"].tap() }
        app.buttons["done-entry"].tap()
        XCTAssertFalse(totals.isHittable, "The footer scrolls with an overflowing grid")
        let lowerGutter = app.coordinate(withNormalizedOffset: CGVector(dx: 0.04, dy: 0.82))
        let upperGutter = app.coordinate(withNormalizedOffset: CGVector(dx: 0.04, dy: 0.24))
        for _ in 0..<4 where !addRound.isHittable {
            lowerGutter.press(forDuration: 0.05, thenDragTo: upperGutter)
        }
        XCTAssertTrue(addRound.isHittable, "Add Round at \(addRound.frame), totals at \(totals.frame)")
        XCTAssertTrue(totals.isHittable)
        XCTAssertGreaterThan(totals.frame.minY, app.textFields["score-24-0"].frame.minY)
    }

    // MARK: - Helpers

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

    /// Types one score per player into the first round using the keyboard bar's Next key, then dismisses the keyboard.
    @MainActor
    private func enterScores(_ scores: [String]) {
        app.textFields["score-0-0"].tap()
        for score in scores {
            if !score.isEmpty { app.typeText(score) }
            app.buttons["next-cell"].tap()
        }
        app.buttons["done-entry"].tap()
    }
}

private extension XCUIElement {
    /// A point on the round dial's label track, at an angle measured from its bottom edge (0°) up to its right edge (90°).
    func point(atDegrees degrees: Double, track: Double = 0.8) -> XCUICoordinate {
        let radians = degrees * .pi / 180
        return coordinate(withNormalizedOffset: CGVector(dx: 1 - track * cos(radians), dy: 1 - track * sin(radians)))
    }
}
