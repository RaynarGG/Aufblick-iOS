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

        let app = launch(scene: "ready", toDos: "broken", language: "de", appearance: "dark")
        capture("de-dark-today-list-unreadable")
        app.tabBars.buttons["To-dos"].tap()
        XCTAssertTrue(app.any("toDoNotice").waitForExistence(timeout: 5))
        capture("de-dark-todos-unreadable")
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
        expectOnce("Buy milk", in: app)
        XCTAssertFalse(app.keyboards.element.exists)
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

        // The list has scrolled to the new ones.
        if !app.buttons["Water the plants"].exists { app.swipeDown() }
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

    /// A new to-do comes into view, however long the list is.
    @MainActor func testNewOnesComeIntoView() {
        let app = openList(toDos: "many")
        app.any("addToDo").tap()
        for toDo in ["Buy milk", "Buy bread", "Call Ben", "Read"] {
            app.any("addToDo").typeText("\(toDo)\n")
            XCTAssertTrue(app.buttons[toDo].waitForExistence(timeout: 5))
        }
        settle(app)
        XCTAssertTrue(app.keyboards.element.exists)
        XCTAssertTrue(app.buttons["Read"].isHittable)
        XCTAssertLessThanOrEqual(app.buttons["Read"].frame.maxY, app.any("addToDo").frame.minY)
        capture("en-light-todos-new-one-in-view")
    }

    /// "I'm In" replaces the list on Today, together with the field someone was just writing in.
    @MainActor func testStartingKeepsWhatWasWritten() {
        let app = launch(scene: "ready", toDos: "few")
        write("Buy milk", in: app)
        capture("en-light-today-writing")
        XCTAssertTrue(app.buttons["start"].isHittable)
        app.buttons["start"].tap()
        XCTAssertTrue(app.buttons["finish"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.keyboards.element.waitForNonExistence(timeout: 5))
        app.tabBars.buttons["To-Dos"].tap()
        expectOnce("Buy milk", in: app)
    }

    /// Without a list, Today shows the field in another place. What was written becomes the new list.
    @MainActor func testCheckingOffTheOnlyToDoKeepsWhatWasWritten() {
        let app = launch(scene: "ready", toDos: "one")
        write("Buy milk", in: app)
        app.buttons["Check off Call the dentist"].tap()
        XCTAssertTrue(app.staticTexts["status"].waitForLabel(containing: "Call the dentist"))
        expectOnce("Buy milk", in: app)
        XCTAssertTrue(app.buttons["Buy milk"].isSelected)
        XCTAssertFalse(app.keyboards.element.exists)
    }

    @MainActor func testMovingOnKeepsWhatWasWritten() {
        let app = openList(toDos: "few")
        // From the free line to a to-do …
        write("Buy milk", in: app)
        app.buttons["Water the plants"].tap()
        let field = app.any("editToDo")
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        expectOnce("Buy milk", in: app)
        // … from there to another one …
        field.typeText(" today")
        app.buttons["Call the dentist"].tap()
        expectOnce("Water the plants today", in: app)
        XCTAssertFalse(app.buttons["Call the dentist"].exists)
        field.typeText(" at 9")
        // … and out of the app.
        XCUIDevice.shared.press(.home)
        XCTAssertTrue(app.wait(for: .runningBackground, timeout: 10))
        app.activate()
        XCTAssertTrue(app.staticTexts["status"].waitForExistence(timeout: 10))
        XCTAssertFalse(app.keyboards.element.exists)
        app.tabBars.buttons["To-Dos"].tap()
        expectOnce("Call the dentist at 9", in: app)
        expectOnce("Water the plants today", in: app)
        expectOnce("Buy milk", in: app)
        XCTAssertFalse(field.exists)
    }

    /// In the background, iOS can end the app at any time.
    @MainActor func testLeavingTheAppSavesWhatWasWritten() {
        let app = openList(toDos: "newFile")
        write("Buy milk", in: app)
        XCUIDevice.shared.press(.home)
        XCTAssertTrue(app.wait(for: .runningBackground, timeout: 10))
        sleep(1)
        app.terminate()
        expectOnce("Buy milk", in: openList(toDos: "file"))
    }

    /// In a field that can grow, Return writes a new line where the cursor is. It has to mean "done" anyway.
    @MainActor func testReturnInTheMiddleOfAWord() {
        let app = openList(toDos: "few")
        write("plants", in: app)
        let new = app.any("addToDo")
        moveCursorToStart(of: new, in: app)
        new.typeText("house")
        new.typeText("\n")
        expectOnce("houseplants", in: app)
        XCTAssertFalse(app.buttons["plants"].exists)

        app.buttons["Water the plants"].tap()
        let field = app.any("editToDo")
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        moveCursorToStart(of: field, in: app)
        field.typeText("Under")
        field.typeText("\n")
        expectOnce("UnderWater the plants", in: app)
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
        // iOS starts the drag some time after it lifted the row. On a busy Mac that took longer than the whole way
        // to the target, so the finger waits there. Otherwise the row falls back to its old place.
        first.press(forDuration: 1, thenDragTo: third, withVelocity: .slow, thenHoldForDuration: 2)
        settle(app)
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
        let app = openList(toDos: "full")
        XCTAssertFalse(app.any("toDoNotice").exists)
        write("Buy milk\n", in: app)
        app.any("addToDo").typeText("\n")
        XCTAssertTrue(app.keyboards.element.waitForNonExistence(timeout: 5))
        expectOnce("Buy milk", in: app)
        app.swipeDown()
        XCTAssertTrue(app.any("toDoNotice").waitForLabel(containing: "can’t be saved"))
        capture("en-light-todos-not-saved")
    }

    /// Nobody should think that their to-dos are gone. They come back as soon as the list can be opened, together
    /// with what was written meanwhile.
    @MainActor func testTheListCannotBeOpenedAtFirst() throws {
        let app = launch(scene: "ready", toDos: "late")
        let notice = app.any("toDoNotice")
        XCTAssertTrue(notice.waitForLabel(containing: "still there"))
        capture("en-light-today-list-unreadable")
        try audit(app)
        app.tabBars.buttons["To-Dos"].tap()
        XCTAssertTrue(notice.waitForLabel(containing: "still there"))
        XCTAssertFalse(app.staticTexts["All Clear"].exists)
        capture("en-light-todos-unreadable")
        write("Buy milk\n", in: app)
        XCTAssertTrue(app.buttons["Buy milk"].waitForExistence(timeout: 5))
        XCTAssertTrue(notice.exists)

        XCUIDevice.shared.press(.home)
        XCTAssertTrue(app.wait(for: .runningBackground, timeout: 10))
        app.activate()
        XCTAssertTrue(app.buttons["Call the dentist"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.buttons["Call the dentist"].isSelected)
        XCTAssertFalse(notice.exists)
        XCTAssertTrue(app.buttons["All To-Dos (6)"].exists)
        app.tabBars.buttons["To-Dos"].tap()
        expectOnce("Buy milk", in: app)
        XCTAssertGreaterThan(app.buttons["Buy milk"].frame.minY, app.buttons["Sort the photos"].frame.minY)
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
        settle(app)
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
        for toDos in ["many", "empty", "broken"] {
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

    /// The app that someone reached for stands on the way into the apps, and only there: ideas and to-dos stay first.
    @MainActor func testTheAppSomeoneReachedFor() {
        let app = launch(scene: "ready", toDos: "few", reached: "example")
        let reached = app.any("reached"), startSession = app.buttons["startSession"]
        capture("en-light-today-reached-top")
        XCTAssertTrue(app.buttons["Call the dentist"].isSelected)
        XCTAssertTrue(reached.exists)
        XCTAssertFalse(app.windows.firstMatch.frame.contains(reached.frame))
        app.swipeUp()
        settle(app)
        capture("en-light-today-reached")
        XCTAssertGreaterThan(reached.frame.minY, app.buttons["otherIdeas"].frame.maxY)
        XCTAssertLessThan(reached.frame.maxY, startSession.frame.minY)

        startSession.tap()
        let confirm = app.buttons["confirmSession"]
        XCTAssertTrue(confirm.waitForExistence(timeout: 5))
        settle(app)
        capture("en-light-session-picker-reached")
        XCTAssertTrue(app.staticTexts["Opens all your protected apps."].exists)
        confirm.tap()
        XCTAssertTrue(app.staticTexts["status"].waitForLabel(containing: "Your Session Is Running"))
        XCTAssertFalse(reached.exists)
    }

    @MainActor func testTheAppSomeoneReachedForInGermanAndDark() {
        let app = launch(scene: "ready", reached: "example", language: "de", appearance: "dark")
        app.swipeUp()
        settle(app)
        capture("de-dark-today-reached")
        app.buttons["startSession"].tap()
        XCTAssertTrue(app.buttons["confirmSession"].waitForExistence(timeout: 5))
        settle(app)
        capture("de-dark-session-picker-reached")
    }

    @MainActor func testTheAppSomeoneReachedForWithLargestText() {
        let app = launch(scene: "ready", reached: "example", language: "de", extra: largestText)
        for _ in 0..<8 where !app.buttons["startSession"].isHittable { app.swipeUp() }
        settle(app)
        capture("de-light-today-largest-text-reached")
        app.buttons["startSession"].tap()
        let confirm = app.buttons["confirmSession"]
        XCTAssertTrue(confirm.waitForExistence(timeout: 5))
        settle(app)
        capture("de-light-session-picker-largest-text-reached")
        let choice = app.buttons.matching(NSPredicate(format: "label BEGINSWITH '5' AND label ENDSWITH 'Min.'")).firstMatch
        let note = app.staticTexts["breakNote"]
        XCTAssertTrue(choice.isSelected)
        XCTAssertLessThanOrEqual(choice.frame.maxY, note.frame.minY)
        XCTAssertLessThanOrEqual(note.frame.maxY, confirm.frame.minY)
        XCTAssertTrue(app.windows.firstMatch.frame.contains(confirm.frame))

        // Everything else comes into view above the note. The finger starts beside the lengths: when a Mac hung for
        // seconds, all of the drag arrived at once, and the length below the finger took it for a tap.
        let last = app.staticTexts["Öffnet alle deine geschützten Apps."]
        let from = app.coordinate(withNormalizedOffset: CGVector(dx: 0.02, dy: 0.4))
        let to = app.coordinate(withNormalizedOffset: CGVector(dx: 0.02, dy: 0.2))
        for _ in 0..<8 where last.frame.maxY > note.frame.minY { from.press(forDuration: 0.1, thenDragTo: to) }
        settle(app)
        capture("de-light-session-picker-largest-text-reached-end")
        XCTAssertLessThanOrEqual(last.frame.maxY, note.frame.minY)
        XCTAssertTrue(choice.isSelected)
    }

    /// Whoever decides for something else doesn't need to be reminded of the app.
    @MainActor func testDecidingAgainstTheApp() {
        var app = launch(scene: "ready", reached: "example")
        app.buttons["start"].tap()
        XCTAssertTrue(app.buttons["finish"].waitForExistence(timeout: 5))
        expectNoReach(in: app)
        capture("en-light-today-doing-after-reached")

        app = launchWithOpenPicker()
        app.buttons["Not Now"].tap()
        expectNoReach(in: app)

        app = launchWithOpenPicker()
        app.navigationBars.firstMatch.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
            .press(forDuration: 0.1, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.98)))
        expectNoReach(in: app)
    }

    /// The picker also closes when the app goes to the background. Nobody has decided anything then.
    @MainActor func testLeavingTheAppIsNoDecision() {
        let app = launchWithOpenPicker()
        XCUIDevice.shared.press(.home)
        XCTAssertTrue(app.wait(for: .runningBackground, timeout: 10))
        app.activate()
        XCTAssertTrue(app.buttons["confirmSession"].waitForNonExistence(timeout: 10))
        settle(app)
        XCTAssertTrue(app.any("reached").exists)
    }

    @MainActor private func launchWithOpenPicker() -> XCUIApplication {
        let app = launch(scene: "ready", reached: "example")
        app.buttons["startSession"].tap()
        XCTAssertTrue(app.buttons["confirmSession"].waitForExistence(timeout: 5))
        settle(app)
        return app
    }

    @MainActor private func expectNoReach(in app: XCUIApplication, line: UInt = #line) {
        XCTAssertTrue(app.buttons["confirmSession"].waitForNonExistence(timeout: 5), line: line)
        settle(app)
        XCTAssertTrue(app.buttons["startSession"].exists, line: line)
        XCTAssertFalse(app.any("reached").exists, line: line)
    }

    /// Next to the emergency pass, the app would advertise it.
    @MainActor func testABreakDoesNotNameTheApp() {
        for scene in ["pause", "limit"] {
            let app = launch(scene: scene, reached: "example")
            XCTAssertTrue(app.buttons["Use Emergency Pass"].exists)
            XCTAssertFalse(app.any("reached").exists)
        }
    }

    /// After a few minutes the moment has passed, even if the screen stays open.
    @MainActor func testAReachEndsByItself() {
        let app = launch(scene: "ready", reached: "ending")
        XCTAssertTrue(app.any("reached").exists)
        XCTAssertTrue(app.any("reached").waitForNonExistence(timeout: 150))
        XCTAssertTrue(app.buttons["startSession"].exists)
    }

    /// iOS decides what it draws for a token. The way into the apps has to work even if that is nothing.
    @MainActor func testATokenThatIOSDoesNotKnow() {
        let app = launch(scene: "ready", reached: "unknown")
        // Otherwise this would only show the stand-in for the simulator.
        XCTAssertFalse(app.staticTexts["Example App"].exists)
        app.swipeUp()
        settle(app)
        capture("en-light-today-reached-unknown")
        app.buttons["startSession"].tap()
        XCTAssertTrue(app.buttons["confirmSession"].waitForExistence(timeout: 5))
        capture("en-light-session-picker-reached-unknown")

        // How much room iOS keeps free for it.
        let large = launch(scene: "ready", reached: "unknown", extra: largestText)
        for _ in 0..<8 where !large.buttons["startSession"].isHittable { large.swipeUp() }
        settle(large)
        capture("en-light-today-reached-unknown-largest-text")
    }

    /// The screen has to turn back to day by itself when the break is over.
    @MainActor func testBreakEnds() {
        let app = launch(scene: "waking", reached: "example", appearance: "system")
        let status = app.staticTexts["status"]
        XCTAssertTrue(status.label.contains("Time for a Break"))
        XCTAssertFalse(app.any("reached").exists)
        XCTAssertTrue(status.waitForLabel(containing: "Look Up for a Moment", timeout: 90), "Still shows: \(status.label)")
        settle(app)
        capture("en-light-today-after-break")
        // Whoever reached for an app during the break can start now.
        XCTAssertTrue(app.any("reached").exists)
    }

    @MainActor func testAccessibilityAudit() throws {
        for scene in ["setup", "ready", "pause"] {
            try audit(launch(scene: scene))
        }
        try audit(openList(toDos: "empty"))
        capture("en-light-todos-empty")
    }

    /// The other audits only see the top of Today.
    @MainActor func testAuditingTheWayIntoTheApps() throws {
        // Shows everything the audits find in one run.
        continueAfterFailure = true
        let app = launch(scene: "ready", reached: "example")
        app.swipeUp()
        settle(app)
        XCTAssertTrue(app.windows.firstMatch.frame.contains(app.any("reached").frame))
        try audit(app)
        app.buttons["startSession"].tap()
        XCTAssertTrue(app.buttons["confirmSession"].waitForExistence(timeout: 5))
        settle(app)
        try audit(app, inSheet: true)
    }

    /// Contrast is computed from the palette instead: the audit misjudges text on gradients.
    /// In a sheet, iOS itself limits how large the text in the navigation bar gets. Only that is let through.
    @MainActor private func audit(_ app: XCUIApplication, inSheet: Bool = false) throws {
        // One by one, because each audit has to finish within a fixed time, and two at once took too long on a busy Mac.
        for check: XCUIAccessibilityAuditType in [.hitRegion, .sufficientElementDescription, .dynamicType, .textClipped] {
            if inSheet { pullUpSheet(in: app) }
            try app.performAccessibilityAudit(for: check) { issue in
                guard inSheet, check == .dynamicType, let label = issue.element?.label else { return false }
                return app.navigationBars.descendants(matching: .any)[label].exists
            }
        }
    }

    /// The audit tries every text size. A sheet that jumps from half to full height meanwhile makes it report text as
    /// clipped that is complete at every size.
    @MainActor private func pullUpSheet(in app: XCUIApplication) {
        let bar = app.navigationBars.firstMatch
        let top = app.frame.height * 0.2
        for _ in 0..<3 where bar.frame.minY > top {
            bar.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
                .press(forDuration: 0.1, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.05)))
            settle(app)
        }
        XCTAssertLessThan(bar.frame.minY, top)
    }

    @MainActor private func write(_ text: String, in app: XCUIApplication) {
        app.any("addToDo").tap()
        app.any("addToDo").typeText(text)
    }

    @MainActor private func moveCursorToStart(of field: XCUIElement, in app: XCUIApplication) {
        // Right after another tap it would count as a double tap and select the word.
        settle(app)
        field.coordinate(withNormalizedOffset: CGVector(dx: 0, dy: 0.5)).withOffset(CGVector(dx: 2, dy: 0)).tap()
    }

    /// Something saved twice would only show up a moment later, so this waits before it counts.
    @MainActor private func expectOnce(
        _ toDo: String, in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line
    ) {
        let rows = app.buttons.matching(NSPredicate(format: "label == %@", toDo))
        XCTAssertTrue(rows.firstMatch.waitForExistence(timeout: 5), toDo, file: file, line: line)
        settle(app)
        XCTAssertEqual(rows.count, 1, toDo, file: file, line: line)
    }

    /// Gives animations a moment to finish.
    @MainActor private func settle(_ app: XCUIApplication) {
        XCTAssertFalse(app.staticTexts["never"].waitForExistence(timeout: 1))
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
        scene: String, toDos: String = "empty", reached: String = "nothing", language: String = "en",
        appearance: String = "light", extra: [String] = []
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
            "-reached", reached,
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
