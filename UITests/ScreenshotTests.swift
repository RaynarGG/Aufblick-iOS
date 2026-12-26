import XCTest

/// Walks through every state of the app. CI exports the screenshots, so agents and people can see
/// the result without a Mac.
final class ScreenshotTests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    @MainActor func testEnglishLight() {
        for scene in ["setup", "ready", "session", "pause", "limit"] {
            launch(scene: scene)
            capture("en-light-today-\(scene)")
        }
    }

    @MainActor func testGermanDark() {
        for scene in ["setup", "ready", "session", "pause", "limit"] {
            launch(scene: scene, language: "de", appearance: "dark")
            capture("de-dark-today-\(scene)")
        }
    }

    @MainActor func testToDosInGermanAndDark() {
        // Without `-appearance dark`, so the break has to turn both tabs dark by itself.
        for (scene, appearance) in [("ready", "dark"), ("pause", "light")] {
            let app = launch(scene: scene, toDos: "many", language: "de", appearance: appearance)
            capture("de-\(appearance)-today-\(scene)-with-todos")
            app.tabBars.buttons["To-dos"].tap()
            XCTAssertTrue(app.buttons["Pflanzen gießen"].waitForExistence(timeout: 5))
            capture("de-\(appearance)-todos-\(scene)")
        }
        launch(scene: "ready", language: "de", appearance: "dark").tabBars.buttons["To-dos"].tap()
        capture("de-dark-todos-empty")
    }

    /// Someone with a list lands on their own first line, someone without on the first idea. Both see
    /// exactly one main button.
    @MainActor func testOneMainButton() throws {
        XCTAssertEqual(launch(scene: "ready").buttons.matching(identifier: "start").count, 1)

        let app = launch(scene: "ready", toDos: "many")
        let start = app.buttons.matching(identifier: "start")
        XCTAssertEqual(start.count, 1)
        XCTAssertTrue(app.buttons["Call the dentist"].isSelected)
        XCTAssertFalse(app.buttons["Pump up the bike"].exists)
        XCTAssertTrue(app.buttons["All To-Dos (5)"].exists)
        capture("en-light-today-with-todos")
        try audit(app)

        app.buttons["Water the plants"].tap()
        XCTAssertEqual(start.count, 1)
        start.element.tap()
        let finish = app.buttons["finish"]
        XCTAssertTrue(finish.waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Water the plants"].exists)
        finish.tap()
        XCTAssertTrue(app.staticTexts["status"].waitForLabel(containing: "Water the plants"))
        XCTAssertFalse(app.buttons["Water the plants"].exists)
        XCTAssertTrue(app.buttons["Pump up the bike"].exists)

        app.buttons["Check off Call the dentist"].tap()
        XCTAssertTrue(app.staticTexts["status"].waitForLabel(containing: "Call the dentist"))
        capture("en-light-today-todo-finished")
        app.swipeUp()
        XCTAssertTrue(app.staticTexts["Done today: 2"].exists)
    }

    @MainActor func testAddingAToDoOnToday() {
        let app = launch(scene: "ready")
        app.swipeUp()
        app.any("addToDo").tap()
        app.any("addToDo").typeText("Buy milk\n")
        XCTAssertTrue(app.buttons["Buy milk"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["Buy milk"].isSelected)
        XCTAssertEqual(app.buttons.matching(identifier: "start").count, 1)
        // Gives the keyboard and the scrolling a moment to finish.
        XCTAssertFalse(app.keyboards.element.waitForExistence(timeout: 1))
        capture("en-light-today-first-todo")
    }

    @MainActor func testTheList() {
        let app = openList(toDos: "many")
        capture("en-light-todos")

        // Several in a row, without tapping the field again. An empty line ends it.
        app.any("addToDo").tap()
        app.any("addToDo").typeText("Buy milk\n")
        XCTAssertTrue(app.buttons["Buy milk"].waitForExistence(timeout: 5))
        app.any("addToDo").typeText("Buy bread")
        capture("en-light-todos-writing")
        app.any("addToDo").typeText("\n")
        app.any("addToDo").typeText("\n")
        XCTAssertTrue(app.keyboards.element.waitForNonExistence(timeout: 5))
        XCTAssertTrue(app.buttons["Buy bread"].exists)

        app.buttons["Water the plants"].tap()
        XCTAssertTrue(app.any("editToDo").waitForExistence(timeout: 5))
        capture("en-light-todos-editing")
        app.any("editToDo").typeText(" today\n")
        XCTAssertTrue(app.buttons["Water the plants today"].waitForExistence(timeout: 5))

        app.buttons["Check off Call the dentist"].tap()
        XCTAssertTrue(app.buttons["Call the dentist"].waitForNonExistence(timeout: 5))
        app.any("Done (3)").tap()
        let reopen = app.buttons["Reopen Call the dentist"]
        XCTAssertTrue(reopen.waitForExistence(timeout: 5))
        capture("en-light-todos-done")
        reopen.tap()
        XCTAssertTrue(app.buttons["Call the dentist"].waitForExistence(timeout: 5))
        XCTAssertLessThan(app.buttons["Call the dentist"].frame.minY, app.buttons["Water the plants today"].frame.minY)
    }

    /// Short enough to fit the screen at the largest text size. Rows that scroll away are unloaded, and the
    /// audit takes that for text that doesn't grow.
    @MainActor func testAuditingTheList() throws {
        let app = openList(toDos: "few")
        app.buttons["Check off Call the dentist"].tap()
        XCTAssertTrue(app.any("Done (1)").waitForExistence(timeout: 5))
        try audit(app)
        app.any("Done (1)").tap()
        XCTAssertTrue(app.buttons["Reopen Call the dentist"].waitForExistence(timeout: 5))
        try audit(app)
    }

    @MainActor func testUndoingADeletion() throws {
        let app = openList(toDos: "few")
        for toDo in ["Call the dentist", "Water the plants"] {
            app.buttons[toDo].swipeLeft()
            if app.buttons["Delete"].waitForExistence(timeout: 2) { app.buttons["Delete"].tap() }
            XCTAssertTrue(app.buttons[toDo].waitForNonExistence(timeout: 5))
        }
        XCTAssertTrue(app.staticTexts["All Clear"].exists)
        capture("en-light-todos-deleted")
        try audit(app)
        // The last one comes back first, and both to their old place.
        app.buttons["undoDelete"].tap()
        XCTAssertTrue(app.buttons["Water the plants"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["Call the dentist"].exists)
        app.buttons["undoDelete"].tap()
        XCTAssertTrue(app.buttons["Call the dentist"].waitForExistence(timeout: 5))
        XCTAssertLessThan(app.buttons["Call the dentist"].frame.minY, app.buttons["Water the plants"].frame.minY)
        XCTAssertFalse(app.buttons["undoDelete"].exists)
    }

    @MainActor func testReordering() {
        let app = openList(toDos: "many")
        let first = app.buttons["Call the dentist"], third = app.buttons["Pick a gift for Grandma"]
        first.press(forDuration: 1, thenDragTo: third, withVelocity: .slow, thenHoldForDuration: 0.5)
        // Gives the row a moment to settle.
        XCTAssertFalse(app.staticTexts["never"].waitForExistence(timeout: 1))
        XCTAssertGreaterThan(first.frame.minY, third.frame.minY)
        app.tabBars.buttons["Today"].tap()
        XCTAssertTrue(app.buttons["Water the plants"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["Water the plants"].isSelected)
    }

    /// "Write Down One Thing" leads to the list, ready to write. Writing something down finishes it.
    @MainActor func testAnIdeaThatOpensTheList() {
        let app = launch(scene: "ready")
        app.buttons["Low"].tap()
        let idea = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Write Down One Thing'")).firstMatch
        for _ in 0..<15 where !idea.exists { app.buttons["otherIdeas"].tap() }
        XCTAssertTrue(idea.exists)
        idea.tap()
        app.buttons["start"].tap()
        XCTAssertTrue(app.keyboards.element.waitForExistence(timeout: 5))
        app.any("addToDo").typeText("Buy milk\n")
        XCTAssertTrue(app.buttons["Buy milk"].waitForExistence(timeout: 5))
        app.any("addToDo").typeText("\n")
        XCTAssertTrue(app.keyboards.element.waitForNonExistence(timeout: 5))
        app.tabBars.buttons["Today"].tap()
        XCTAssertTrue(app.staticTexts["status"].waitForLabel(containing: "Write Down One Thing"))
        XCTAssertTrue(app.buttons["Buy milk"].isSelected)
    }

    @MainActor func testTheListSurvivesARestart() {
        let app = openList(toDos: "newFile")
        app.any("addToDo").tap()
        app.any("addToDo").typeText("Buy milk\n")
        XCTAssertTrue(app.buttons["Buy milk"].waitForExistence(timeout: 5))
        app.terminate()
        XCTAssertTrue(openList(toDos: "file").buttons["Buy milk"].waitForExistence(timeout: 5))
    }

    @MainActor func testSaysSoWhenTheListCannotBeSaved() {
        let app = openList(toDos: "broken")
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label CONTAINS 'saved'")).firstMatch.exists)
        capture("en-light-todos-not-saved")
    }

    /// Whoever comes back from the shield has to land on Today, even if the list was open before.
    @MainActor func testComingBackShowsToday() {
        let app = openList(toDos: "few")
        XCUIDevice.shared.press(.home)
        XCTAssertTrue(app.wait(for: .runningBackground, timeout: 10))
        app.activate()
        XCTAssertTrue(app.staticTexts["status"].waitForExistence(timeout: 10))
    }

    /// What someone sees who comes from the shield and scrolls down.
    @MainActor func testEndOfTodayScreen() {
        for (scene, appearance) in [("ready", "light"), ("pause", "dark")] {
            launch(scene: scene, language: "de", appearance: appearance).swipeUp()
            capture("de-\(appearance)-today-\(scene)-end")
        }
    }

    @MainActor func testDoingAnIdea() throws {
        let app = launch(scene: "ready")
        let top = app.staticTexts["status"].frame.minY
        app.buttons["Low"].tap()
        app.buttons["otherIdeas"].tap()
        app.buttons["start"].tap()
        let finish = app.buttons["finish"]
        XCTAssertTrue(finish.waitForExistence(timeout: 5))
        // Gives the scrolling a moment to finish.
        XCTAssertFalse(app.staticTexts["never"].waitForExistence(timeout: 1))
        XCTAssertEqual(app.staticTexts["status"].frame.minY, top, accuracy: 1)
        capture("en-light-today-doing")
        try audit(app)
        finish.tap()
        XCTAssertTrue(app.staticTexts["status"].waitForLabel(containing: "Well Done!"))
        XCTAssertTrue(app.staticTexts["Done today: 1"].exists)
        capture("en-light-today-finished")
    }

    @MainActor func testLargestText() {
        let app = launch(scene: "ready", language: "de", extra: largestText)
        capture("de-light-today-largest-text")
        app.swipeUp()
        capture("de-light-today-largest-text-ideas")
    }

    @MainActor func testToDosWithLargestText() {
        for toDos in ["many", "empty"] {
            let app = launch(scene: "ready", toDos: toDos, language: "de", extra: largestText)
            if toDos == "many" {
                app.swipeUp()
                capture("de-light-today-largest-text-with-todos")
            }
            app.tabBars.buttons["To-dos"].tap()
            XCTAssertTrue(app.any("addToDo").waitForExistence(timeout: 5))
            capture("de-light-todos-largest-text-\(toDos)")
        }
    }

    @MainActor func testStartingASession() {
        let app = launch(scene: "ready")
        app.buttons["startSession"].tap()
        let start = app.buttons["confirmSession"]
        XCTAssertTrue(start.waitForExistence(timeout: 5))
        capture("en-light-session-picker")
        start.tap()
        let status = app.staticTexts["status"]
        XCTAssertTrue(status.waitForExistence(timeout: 5))
        XCTAssertTrue(status.waitForLabel(containing: "Your Session Is Running"))
    }

    /// The screen has to turn back to day by itself when the break is over.
    @MainActor func testBreakEnds() {
        let app = launch(scene: "waking", appearance: "system")
        let status = app.staticTexts["status"]
        XCTAssertTrue(status.label.contains("Time for a Break"))
        XCTAssertTrue(status.waitForLabel(containing: "Look Up for a Moment", timeout: 30), "Still shows: \(status.label)")
        // Gives the change of color a moment to finish.
        XCTAssertFalse(app.staticTexts["never"].waitForExistence(timeout: 1))
        capture("en-light-today-after-break")
    }

    @MainActor func testAccessibilityAudit() throws {
        for scene in ["setup", "ready", "pause"] {
            try audit(launch(scene: scene))
        }
        try audit(openList(toDos: "empty"))
        capture("en-light-todos-empty")
    }

    /// Contrast is computed from the palette instead: the audit misjudges text on gradients.
    @MainActor private func audit(_ app: XCUIApplication) throws {
        // In two steps, because one audit has to finish within a fixed time.
        try app.performAccessibilityAudit(for: [.hitRegion, .sufficientElementDescription])
        try app.performAccessibilityAudit(for: [.dynamicType, .textClipped])
    }

    private let largestText = ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]

    @MainActor private func openList(toDos: String) -> XCUIApplication {
        let app = launch(scene: "ready", toDos: toDos)
        app.tabBars.buttons["To-Dos"].tap()
        XCTAssertTrue(app.any("addToDo").waitForExistence(timeout: 5))
        return app
    }

    @MainActor @discardableResult
    private func launch(
        scene: String, toDos: String = "empty", language: String = "en", appearance: String = "light",
        extra: [String] = []
    ) -> XCUIApplication {
        let app = XCUIApplication()
        // The ideas depend on the time of day, so for the app it's always between 2 and 3 PM.
        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = .gmt
        let offset = 14 - utc.component(.hour, from: .now)
        app.launchEnvironment = ["TZ": offset < 0 ? "Etc/GMT+\(-offset)" : "Etc/GMT-\(offset)"]
        app.launchArguments = [
            "-scene", scene,
            "-todos", toDos,
            "-appearance", appearance,
            "-AppleLanguages", "(\(language))",
            "-AppleLocale", language == "de" ? "de_DE" : "en_US",
        ] + extra
        app.launch()
        XCTAssertTrue(app.staticTexts["status"].waitForExistence(timeout: 15))
        return app
    }

    @MainActor private func capture(_ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}

private extension XCUIApplication {
    /// A field that can grow is a text view, others are text fields. The tests needn't know.
    @MainActor func any(_ identifier: String) -> XCUIElement {
        descendants(matching: .any).matching(identifier: identifier).firstMatch
    }
}

private extension XCUIElement {
    @MainActor func waitForLabel(containing text: String, timeout: TimeInterval = 5) -> Bool {
        let predicate = NSPredicate(format: "label CONTAINS %@", text)
        return XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: predicate, object: self)], timeout: timeout) == .completed
    }
}
