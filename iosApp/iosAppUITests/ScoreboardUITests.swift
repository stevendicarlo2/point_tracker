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
        app.staticTexts["Hearts"].tap()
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
        XCTAssertEqual(grace.label, "1. Grace, 8 points, leading")

        XCUIDevice.shared.orientation = .portrait
        XCTAssertTrue(app.textFields["score-0-0"].waitForExistence(timeout: 5), "Portrait returns to the grid")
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
    func testTotalsAndAddRoundStayOnScreenWhenRoundsOverflow() throws {
        startMatch(with: ["Ada", "Grace"])
        let addRound = app.buttons["Add Round"]
        for _ in 0..<14 { addRound.tap() }

        XCTAssertFalse(app.textFields["score-14-0"].isHittable, "Enough rounds to scroll")
        XCTAssertTrue(addRound.isHittable)
        XCTAssertTrue(app.staticTexts["Σ"].isHittable)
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
            app.typeText(score)
            app.buttons["next-cell"].tap()
        }
        app.buttons["Done"].tap()
    }
}
