import XCTest

/// The other blocking method: a moment to think, and then on until the next reminder, as often as someone likes.
/// 15 of the 45 minutes are used already, which doesn't matter here.
final class ReminderTests: XCTestCase {
    private let reminders = ["-method", "reminders"]

    override func setUp() {
        continueAfterFailure = false
    }

    @MainActor func testGoingOnUntilTheNextReminder() throws {
        continueAfterFailure = true
        let app = launch(scene: "ready", reached: "example", extra: reminders)
        XCTAssertTrue(app.staticTexts["status"].label.contains("Look Up for a Moment"))
        expectNoDeal(app)
        scroll(downTo: app.buttons["startSession"], in: app)
        capture("en-light-reminders-today-end")
        try audit(app)
        app.buttons["startSession"].tap()
        let confirm = app.buttons["confirmReminder"]
        XCTAssertTrue(confirm.waitForExistence(timeout: 5))
        XCTAssertTrue(confirm.label.contains("Open for 10"))
        // Nothing to choose, neither a time nor something for afterwards.
        XCTAssertFalse(app.buttons["decideLater"].exists)
        XCTAssertTrue(app.staticTexts["passMessage"].label.contains("next reminder"))
        settle(app)
        capture("en-light-reminders-question")
        confirm.tap()
        XCTAssertTrue(app.staticTexts["status"].waitForLabel(containing: "Your Apps Are Open"))
        XCTAssertTrue(app.staticTexts["status"].label.contains("Next reminder at"))
        for _ in 0..<2 { app.swipeDown() }
        settle(app)
        capture("en-light-reminders-open")
        expectNoDeal(app)
        scroll(downTo: app.staticTexts["When the time is up, the next reminder comes. You can go on right away."], in: app)
        XCTAssertFalse(app.buttons["startSession"].exists)
        try audit(app)
    }

    /// The button is gray until the moment is over. Turning back is always possible, and the next question waits again.
    @MainActor func testTheMomentToThink() throws {
        let app = launch(scene: "ready", reached: "example", language: "de", wait: 20, extra: reminders)
        let confirm = app.buttons["confirmReminder"]
        scroll(downTo: app.buttons["startSession"], in: app)
        app.buttons["startSession"].tap()
        XCTAssertTrue(confirm.waitForExistence(timeout: 5))
        XCTAssertFalse(confirm.isEnabled)
        settle(app)
        capture("de-light-reminders-question-wait")
        XCTAssertTrue(confirm.waitUntilEnabled(timeout: 60))
        capture("de-light-reminders-question-after-the-wait")
        app.buttons["Doch nicht"].tap()
        XCTAssertTrue(confirm.waitForNonExistence(timeout: 5))
        // Whoever turns back isn't reminded of the app any more.
        XCTAssertTrue(app.any("reached").waitForNonExistence(timeout: 5))
        app.buttons["startSession"].tap()
        XCTAssertTrue(confirm.waitForExistence(timeout: 5))
        XCTAssertFalse(confirm.isEnabled)
    }

    @MainActor func testAuditingTheQuestion() throws {
        continueAfterFailure = true
        let app = launch(scene: "ready", wait: 900, extra: reminders)
        scroll(downTo: app.buttons["startSession"], in: app)
        app.buttons["startSession"].tap()
        XCTAssertTrue(app.buttons["confirmReminder"].waitForExistence(timeout: 5))
        settle(app)
        try audit(app, inSheet: "Open Your Apps?")
    }

    /// No break follows: the day goes on, and the way into the apps is there again.
    @MainActor func testTheNextReminder() {
        let app = launch(scene: "closing", appearance: "system", extra: reminders)
        XCTAssertTrue(app.staticTexts["status"].label.contains("Your Apps Are Open"))
        XCTAssertTrue(app.staticTexts["status"].waitForLabel(containing: "Look Up for a Moment", timeout: 90))
        settle(app)
        capture("en-light-reminders-next")
        scroll(downTo: app.buttons["startSession"], in: app)
        XCTAssertTrue(app.buttons["startSession"].isEnabled)
        expectNoDeal(app)
    }

    /// What someone was doing waits for the next reminder instead of running on behind the apps.
    @MainActor func testWhatIsUnderWayWaits() {
        let app = launch(scene: "ready", extra: reminders + ["-doing", "tidyUp"])
        XCTAssertTrue(app.staticTexts["status"].label.contains("You’re On It"))
        scroll(downTo: app.buttons["startSession"], in: app)
        app.buttons["startSession"].tap()
        XCTAssertTrue(app.buttons["confirmReminder"].waitForExistence(timeout: 5))
        app.buttons["confirmReminder"].tap()
        XCTAssertTrue(app.staticTexts["status"].waitForLabel(containing: "Your Apps Are Open"))
        XCTAssertTrue(app.staticTexts["Afterwards"].exists)
        for _ in 0..<2 { app.swipeDown() }
        settle(app)
        capture("en-light-reminders-plan-waits")
        // Another method closes the apps at once. So the plan's turn is now and not in 10 minutes.
        openMethod(app)
        app.buttons["chooseTime"].tap()
        close(app)
        app.buttons["Done"].tap()
        XCTAssertTrue(app.staticTexts["status"].waitForLabel(containing: "Look Up for a Moment"))
        XCTAssertTrue(app.staticTexts["Your Plan"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.staticTexts["Afterwards"].exists)
    }

    /// Nothing is locked, also while the apps are open. Going back to sessions closes them, and the page says so before.
    @MainActor func testChangingTheMethod() throws {
        continueAfterFailure = true
        let app = openMethod(launch(scene: "ready"))
        XCTAssertTrue(app.buttons["chooseTime"].isSelected)
        app.buttons["reminders"].tap()
        XCTAssertTrue(app.buttons["reminders"].isSelected && !app.buttons["chooseTime"].isSelected)
        let stepper = app.steppers.firstMatch
        XCTAssertTrue(stepper.waitForExistence(timeout: 5))
        settle(app)
        capture("en-light-method-reminders")
        try audit(app, inSheet: "Blocking Method")
        // 10, 15, 30, and there it ends.
        for _ in 0..<3 where stepper.buttons["Increment"].isEnabled { stepper.buttons["Increment"].tap() }
        close(app)
        XCTAssertTrue(app.staticTexts["settingsNote"].label.contains("open for 30"), app.staticTexts["settingsNote"].label)
        capture("en-light-settings-reminders")
        app.buttons["How It Works"].tap()
        XCTAssertTrue(app.navigationBars["How It Works"].waitForExistence(timeout: 5))
        settle(app)
        capture("en-light-how-it-works-reminders")
        try audit(app, inSheet: "How It Works")
        app.navigationBars["How It Works"].buttons.firstMatch.tap()
        app.buttons["Done"].tap()

        scroll(downTo: app.buttons["startSession"], in: app)
        app.buttons["startSession"].tap()
        XCTAssertTrue(app.buttons["confirmReminder"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["confirmReminder"].label.contains("30"))
        app.buttons["confirmReminder"].tap()
        XCTAssertTrue(app.staticTexts["status"].waitForLabel(containing: "Your Apps Are Open"))

        openMethod(app)
        XCTAssertTrue(app.buttons["chooseTime"].isEnabled)
        app.buttons["chooseTime"].tap()
        XCTAssertTrue(app.staticTexts["methodNote"].waitForLabel(containing: "your apps close"))
        settle(app)
        capture("en-light-method-closes-apps")
        close(app)
        XCTAssertTrue(app.buttons["chooseAppsInSettings"].isEnabled)
        app.buttons["Done"].tap()
        XCTAssertTrue(app.staticTexts["status"].waitForLabel(containing: "Look Up for a Moment"))
        scroll(downTo: app.buttons["Start Session"], in: app)
        // Still the 15 minutes from before.
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH '15' AND label ENDSWITH 'used'")).firstMatch.exists)
    }

    /// Back to a budget that is used up means that the day is over, so that needs a yes as well.
    @MainActor func testGoingBackToASpentBudgetNeedsAYes() {
        let app = launch(scene: "limit", extra: reminders)
        XCTAssertTrue(app.staticTexts["status"].label.contains("Look Up for a Moment"))
        openMethod(app)
        app.buttons["chooseTime"].tap()
        XCTAssertTrue(app.staticTexts["methodNote"].waitForLabel(containing: "already used 45"))
        close(app)
        app.buttons["Done"].tap()
        let question = app.alerts["Keep Your Apps Closed Until Tomorrow?"]
        XCTAssertTrue(question.waitForExistence(timeout: 5))
        settle(app)
        capture("en-light-method-ends-day")
        question.buttons["Cancel"].tap()
        XCTAssertTrue(question.waitForNonExistence(timeout: 5))
        // Leaving the app is no yes.
        leave(app)
        app.activate()
        XCTAssertTrue(app.staticTexts["status"].waitForLabel(containing: "Look Up for a Moment"))
        expectNoDeal(app)
    }

    @MainActor func testInGermanAndDark() {
        let app = launch(scene: "ready", toDos: "few", language: "de", appearance: "dark", extra: reminders)
        settle(app)
        capture("de-dark-reminders-today")
        scroll(downTo: app.buttons["startSession"], in: app)
        capture("de-dark-reminders-today-end")
        app.buttons["startSession"].tap()
        XCTAssertTrue(app.buttons["confirmReminder"].waitForExistence(timeout: 5))
        settle(app)
        capture("de-dark-reminders-question")
        app.buttons["confirmReminder"].tap()
        XCTAssertTrue(app.staticTexts["status"].waitForLabel(containing: "Deine Apps sind offen"))
        for _ in 0..<2 { app.swipeDown() }
        settle(app)
        capture("de-dark-reminders-open")
        openMethod(app)
        capture("de-dark-method-reminders")
        close(app)
        capture("de-dark-settings-reminders")
        app.buttons["So funktioniert’s"].tap()
        XCTAssertTrue(app.navigationBars["So funktioniert’s"].waitForExistence(timeout: 5))
        settle(app)
        capture("de-dark-how-it-works-reminders")
    }

    @MainActor func testWithLargestText() {
        let app = launch(scene: "ready", reached: "example", language: "de", extra: reminders + largestText)
        settle(app)
        capture("de-light-reminders-today-largest-text")
        scroll(downTo: app.buttons["startSession"], in: app)
        capture("de-light-reminders-today-largest-text-end")
        app.buttons["startSession"].tap()
        let confirm = app.buttons["confirmReminder"]
        XCTAssertTrue(confirm.waitForExistence(timeout: 5))
        settle(app)
        capture("de-light-reminders-question-largest-text")
        XCTAssertTrue(app.windows.firstMatch.frame.contains(confirm.frame))
        confirm.tap()
        XCTAssertTrue(app.staticTexts["status"].waitForLabel(containing: "Deine Apps sind offen"))
        settle(app)
        capture("de-light-reminders-open-largest-text")
        openMethod(app)
        capture("de-light-method-reminders-largest-text")
        scroll(downTo: app.steppers.firstMatch, in: app)
        for _ in 0..<2 { app.swipeUp() }
        settle(app)
        capture("de-light-method-reminders-largest-text-end")
        close(app)
        capture("de-light-settings-reminders-largest-text")
    }

    // MARK: Helpers

    /// Nothing on the screen speaks of a break, a budget, a session or the pass.
    @MainActor private func expectNoDeal(_ app: XCUIApplication, line: UInt = #line) {
        XCTAssertFalse(app.staticTexts.matching(NSPredicate(format: "label ENDSWITH 'used'")).firstMatch.exists, line: line)
        // Not just "break", because an idea may be one.
        for word in ["break of", "time for a break", "budget", "session", "emergency"] {
            let texts = app.staticTexts.matching(NSPredicate(format: "label CONTAINS[c] %@", word))
            XCTAssertEqual(texts.count, 0, "\(word): \(texts.firstMatch.exists ? texts.firstMatch.label : "")", line: line)
            XCTAssertEqual(app.buttons.matching(NSPredicate(format: "label CONTAINS[c] %@", word)).count, 0, word, line: line)
        }
    }

    @MainActor @discardableResult
    private func openMethod(_ app: XCUIApplication, line: UInt = #line) -> XCUIApplication {
        if !app.staticTexts["settingsNote"].exists { app.buttons["settings"].tap() }
        XCTAssertTrue(app.buttons["method"].waitForExistence(timeout: 5), line: line)
        settle(app)
        app.buttons["method"].tap()
        XCTAssertTrue(app.any("chooseTime").waitForExistence(timeout: 5), line: line)
        settle(app)
        return app
    }

    /// Back to the settings.
    @MainActor private func close(_ app: XCUIApplication, line: UInt = #line) {
        let bar = app.navigationBars.matching(NSPredicate(format: "identifier IN {'Blocking Method', 'Blockiermethode'}")).firstMatch
        bar.buttons.firstMatch.tap()
        XCTAssertTrue(app.staticTexts["settingsNote"].waitForExistence(timeout: 5), line: line)
        settle(app)
    }
}
