import XCTest

/// Walks through every state of the app. CI exports the screenshots, so agents and people can see
/// the result without a Mac.
final class ScreenshotTests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    @MainActor func testEnglishLight() throws {
        for scene in ["setup", "ready", "session", "pause", "limit"] {
            launch(scene: scene)
            capture("en-light-today-\(scene)")
            if scene == "ready" { try expectOurAccentColor() }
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
            capture("de-\(appearance)-today-\(scene)-with-todo")
            app.tabBars.buttons["To-dos"].tap()
            XCTAssertTrue(app.buttons["Pflanzen gießen"].waitForExistence(timeout: 5))
            capture("de-\(appearance)-todos-\(scene)")
        }
        launch(scene: "ready", language: "de", appearance: "dark").tabBars.buttons["To-dos"].tap()
        capture("de-dark-todos-empty")

        let app = launch(scene: "ready", toDos: "broken", language: "de", appearance: "dark")
        app.tabBars.buttons["To-dos"].tap()
        XCTAssertTrue(app.any("toDoNotice").waitForExistence(timeout: 5))
        capture("de-dark-todos-unreadable")
    }

    /// To-dos have their own tab. Without an open one, Today only has ideas, even if the list can't be opened.
    @MainActor func testWithoutToDosTodayOnlyHasIdeas() {
        for toDos in ["empty", "broken"] {
            let app = launch(scene: "ready", toDos: toDos)
            let ideas = app.buttons.matching(identifier: "idea")
            XCTAssertEqual(ideas.count, 3, toDos)
            XCTAssertTrue(ideas.element(boundBy: 0).isSelected, toDos)
            XCTAssertEqual(app.buttons.matching(identifier: "start").count, 1, toDos)
            XCTAssertFalse(app.any("addToDo").exists, toDos)
            XCTAssertFalse(app.any("toDoNotice").exists, toDos)
            XCTAssertFalse(app.any("firstToDo").exists, toDos)
            XCTAssertFalse(app.staticTexts["On Your List"].exists, toDos)
        }
    }

    /// Only the first open to-do is on Today, with the one main button. The rest of the list stays in its tab.
    @MainActor func testTheFirstToDo() throws {
        // An idea that opens the list would leave Today.
        let app = launch(scene: "ready", toDos: "many", extra: ["-hidden", "writeToDo"])
        let toDo = app.buttons.matching(identifier: "firstToDo"), start = app.buttons.matching(identifier: "start")
        let idea = app.buttons.matching(identifier: "idea").firstMatch
        XCTAssertEqual(toDo.count, 1)
        XCTAssertEqual(toDo.element.label, "Call the dentist")
        XCTAssertTrue(toDo.element.isSelected)
        XCTAssertFalse(idea.isSelected)
        XCTAssertEqual(start.count, 1)
        XCTAssertFalse(app.any("addToDo").exists)
        let others = NSPredicate(format: "label CONTAINS 'plants' OR label CONTAINS 'Grandma' OR label CONTAINS 'To-Do'")
        XCTAssertEqual(app.scrollViews.descendants(matching: .any).matching(others).count, 0)
        capture("en-light-today-first-todo")
        try audit(app)

        // A tap on an idea takes the button there, and a tap on the to-do brings it back.
        scroll(downTo: idea, in: app)
        idea.tap()
        settle(app)
        XCTAssertTrue(idea.isSelected)
        XCTAssertFalse(toDo.element.isSelected)
        XCTAssertEqual(start.count, 1)
        capture("en-light-today-first-todo-idea-open")
        app.swipeDown()
        settle(app)
        toDo.element.tap()
        XCTAssertTrue(toDo.element.isSelected)

        // Once it's done, the next one takes its place.
        app.buttons["Check off Call the dentist"].tap()
        XCTAssertTrue(app.staticTexts["status"].waitForLabel(containing: "Call the dentist"))
        settle(app)
        XCTAssertEqual(toDo.element.label, "Water the plants")
        XCTAssertTrue(app.staticTexts["Done today: 1"].exists)
        capture("en-light-today-first-todo-finished")
        start.element.tap()
        XCTAssertTrue(app.buttons["finish"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Water the plants"].exists)
        XCTAssertFalse(toDo.element.exists)
    }

    /// A tap on another idea opens that one, and the button moves along.
    @MainActor func testOneMainButton() {
        // One that opens the list would leave Today.
        let app = launch(scene: "ready", extra: ["-hidden", "writeToDo"])
        let ideas = app.buttons.matching(identifier: "idea"), start = app.buttons.matching(identifier: "start")
        XCTAssertEqual(start.count, 1)
        let second = ideas.element(boundBy: 1).label
        ideas.element(boundBy: 1).tap()
        settle(app)
        XCTAssertTrue(ideas.element(boundBy: 1).isSelected)
        XCTAssertFalse(ideas.element(boundBy: 0).isSelected)
        XCTAssertEqual(start.count, 1)
        capture("en-light-today-second-idea")
        start.element.tap()
        XCTAssertTrue(app.buttons["finish"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts[second].exists)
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
        leave(app)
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
        leave(app)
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
            delete(app.buttons[toDo], in: app)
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
        // The order stays, and Today shows the new first one.
        app.tabBars.buttons["Today"].tap()
        XCTAssertTrue(app.buttons["firstToDo"].waitForLabel(containing: "Water the plants"))
        app.tabBars.buttons["To-Dos"].tap()
        XCTAssertTrue(first.waitForExistence(timeout: 5))
        XCTAssertGreaterThan(first.frame.minY, third.frame.minY)
    }

    /// "Write Down One Thing" leads to the list, ready to write. Writing something down finishes it.
    @MainActor func testAnIdeaThatOpensTheList() {
        let app = launch(scene: "ready")
        app.buttons["Low"].tap()
        let idea = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Write Down One Thing'")).firstMatch
        for _ in 0..<15 where !idea.exists { showOtherIdeas(in: app) }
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
        XCTAssertTrue(app.staticTexts["Done today: 1"].exists)
        XCTAssertEqual(app.buttons["firstToDo"].label, "Buy milk")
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
        let app = openList(toDos: "late")
        let notice = app.any("toDoNotice")
        XCTAssertTrue(notice.waitForLabel(containing: "still there"))
        XCTAssertFalse(app.staticTexts["All Clear"].exists)
        capture("en-light-todos-unreadable")
        try audit(app)
        write("Buy milk\n", in: app)
        XCTAssertTrue(app.buttons["Buy milk"].waitForExistence(timeout: 5))
        XCTAssertTrue(notice.exists)

        leave(app)
        app.activate()
        app.tabBars.buttons["Today"].tap()
        XCTAssertTrue(app.buttons["firstToDo"].waitForLabel(containing: "Call the dentist"))
        app.tabBars.buttons["To-Dos"].tap()
        XCTAssertTrue(app.buttons["Call the dentist"].waitForExistence(timeout: 5))
        XCTAssertFalse(notice.exists)
        expectOnce("Buy milk", in: app)
        XCTAssertGreaterThan(app.buttons["Buy milk"].frame.minY, app.buttons["Sort the photos"].frame.minY)
    }

    /// The list can't be opened, but what the user set out to do from it goes on. "Done" works, and the list learns about it.
    @MainActor func testAPlanWithoutTheList() {
        let app = launch(scene: "ready", toDos: "locked")
        let toDo = app.buttons["firstToDo"], finish = app.buttons["finish"]
        XCTAssertEqual(toDo.label, "Call the dentist")
        XCTAssertTrue(toDo.isSelected)
        XCTAssertEqual(app.buttons.matching(identifier: "start").count, 1)
        capture("en-light-today-first-todo-without-list")
        app.buttons["start"].tap()
        XCTAssertTrue(finish.waitForExistence(timeout: 5))

        app.tabBars.buttons["To-Dos"].tap()
        XCTAssertTrue(app.any("toDoNotice").waitForExistence(timeout: 5))
        write("Buy milk\n", in: app)
        XCTAssertTrue(app.buttons["Buy milk"].waitForExistence(timeout: 5))
        // An empty line closes the keyboard, which covers the tab bar.
        app.any("addToDo").typeText("\n")
        XCTAssertTrue(app.keyboards.element.waitForNonExistence(timeout: 5))
        app.tabBars.buttons["Today"].tap()
        XCTAssertTrue(finish.waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Call the dentist"].exists)
        finish.tap()
        XCTAssertTrue(finish.waitForNonExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Done today: 1"].exists)
        XCTAssertTrue(toDo.waitForLabel(containing: "Buy milk"))

        leave(app)
        app.activate()
        XCTAssertTrue(toDo.waitForLabel(containing: "Water the plants"))
        XCTAssertTrue(app.staticTexts["Done today: 1"].exists)
        app.tabBars.buttons["To-Dos"].tap()
        XCTAssertTrue(app.any("Done (3)").waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["Call the dentist"].exists)
        expectOnce("Buy milk", in: app)
    }

    /// Whoever comes back from the shield has to land on Today, even if the list was open before.
    @MainActor func testComingBackShowsToday() {
        let app = openList(toDos: "few")
        leave(app)
        app.activate()
        XCTAssertTrue(app.staticTexts["status"].waitForExistence(timeout: 10))
    }

    /// What someone sees who comes from the shield and scrolls down.
    @MainActor func testEndOfTodayScreen() {
        // The shorter English texts end the page earlier, where the sky has only just gone.
        for (scene, language, appearance) in [("ready", "de", "light"), ("pause", "de", "dark"), ("ready", "en", "light")] {
            let app = launch(scene: scene, language: language, appearance: appearance)
            // Just far enough for Waddle's line to pass behind the clock.
            let start = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.6))
            start.press(
                forDuration: 0, thenDragTo: start.withOffset(CGVector(dx: 0, dy: -50)), withVelocity: .slow,
                thenHoldForDuration: 0.3)
            capture("\(language)-\(appearance)-today-\(scene)-scrolled-a-little")
            app.swipeUp()
            capture("\(language)-\(appearance)-today-\(scene)-end")
        }
    }

    @MainActor func testDoingAnIdea() throws {
        // One that opens the list would leave Today.
        let app = launch(scene: "ready", extra: ["-hidden", "writeToDo"])
        let top = app.staticTexts["status"].frame.minY
        app.buttons["Low"].tap()
        showOtherIdeas(in: app)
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

    /// A long word that has to break once ended in dots, in the row below the open one.
    @MainActor func testALongTitleWithLargestText() {
        let others = [
            "freshAir", "pushUps", "slowBreaths", "goToSleep", "phoneAway", "planTomorrow", "sendMessage",
            "callSomeone", "makePlans", "proudOf", "threeWins", "personalProject", "workOut", "run", "readingNote",
            "practiceMusic", "newMusic", "techTutorial", "cookSomethingNew", "cookAbroad", "createSomething", "sketch",
            "timeOutdoors", "photoOutside", "getTogether", "groupActivity", "tidyUp", "laundry", "dishes",
            "cleanSurface", "trash", "declutter", "stretch", "balance", "hum", "randomPage", "childhoodStory",
            "lookFar", "listenOutside", "deleteApp", "howItWorks", "smellSpices", "inventPizza", "shadesOfBlue",
            "palmDrawing",
        ]
        let app = launch(scene: "ready", language: "de", extra: largestText + ["-hidden", others.joined(separator: ",")])
        // Another row opens, or the title would stand above its reason, where it was never cut off.
        func idea(_ title: String) -> XCUIElement {
            app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", title)).firstMatch
        }
        scroll(downTo: idea("10 Seiten"), in: app)
        idea("10 Seiten").tap()
        settle(app)
        let title = idea("Eine Sache für heute aufschreiben"), screen = app.windows.firstMatch.frame
        for _ in 0..<8 where !title.exists || title.frame.minY < 120 { app.swipeDown(velocity: .slow) }
        for _ in 0..<8 where title.frame.maxY > screen.height * 0.85 { app.swipeUp(velocity: .slow) }
        settle(app)
        capture("de-light-today-largest-text-long-title")
    }

    @MainActor func testToDosWithLargestText() {
        for toDos in ["many", "empty", "broken"] {
            let app = launch(scene: "ready", toDos: toDos, language: "de", extra: largestText)
            if toDos == "many" {
                capture("de-light-today-largest-text-with-todo")
                app.swipeUp()
                settle(app)
                capture("de-light-today-largest-text-with-todo-button")
            }
            app.tabBars.buttons["To-dos"].tap()
            XCTAssertTrue(app.any("addToDo").waitForExistence(timeout: 5))
            capture("de-light-todos-largest-text-\(toDos)")
        }
    }

    /// The app that someone reached for stands on the way into the apps, and only there: the ideas stay first.
    @MainActor func testTheAppSomeoneReachedFor() {
        let app = launch(scene: "ready", reached: "example")
        let reached = app.any("reached"), startSession = app.buttons["startSession"]
        capture("en-light-today-reached-top")
        XCTAssertTrue(app.buttons["start"].isHittable)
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
        let app = launch(scene: "ready", reached: "example", language: "de", appearance: "dark", wait: 9)
        app.swipeUp()
        settle(app)
        capture("de-dark-today-reached")
        app.buttons["startSession"].tap()
        XCTAssertTrue(app.buttons["confirmSession"].waitForExistence(timeout: 5))
        capture("de-dark-session-picker-reached")
    }

    @MainActor func testTheAppSomeoneReachedForWithLargestText() {
        let app = launch(scene: "ready", reached: "example", language: "de", extra: largestText)
        scroll(downTo: app.buttons["startSession"], in: app)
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

        // Everything else comes into view above the note. The finger starts beside the lengths and moves at once. When it
        // rested first, the length next to it was sometimes pressed already, and scrolling no longer ended that.
        let last = app.staticTexts["Öffnet alle deine geschützten Apps."], promise = confirm.label
        let from = app.coordinate(withNormalizedOffset: CGVector(dx: 0.02, dy: 0.4))
        let to = app.coordinate(withNormalizedOffset: CGVector(dx: 0.02, dy: 0.2))
        for _ in 0..<8 where last.frame.maxY > note.frame.minY { from.press(forDuration: 0, thenDragTo: to) }
        settle(app)
        capture("de-light-session-picker-largest-text-reached-end")
        XCTAssertLessThanOrEqual(last.frame.maxY, note.frame.minY)
        // The lengths are too far up by now, but the button still names the same one.
        XCTAssertEqual(confirm.label, promise)
    }

    /// Whoever decides for something else doesn't need to be reminded of the app.
    @MainActor func testDecidingAgainstTheApp() {
        var app = launch(scene: "ready", reached: "example", extra: ["-hidden", "writeToDo"])
        app.buttons["start"].tap()
        XCTAssertTrue(app.buttons["finish"].waitForExistence(timeout: 5))
        expectNoReach(in: app)
        capture("en-light-today-doing-after-reached")

        app = launchWithOpenPicker()
        app.buttons["Not Now"].tap()
        expectNoReach(in: app)

        app = launchWithOpenPicker()
        swipeDownSheet(titled: "How Long?", in: app)
        expectNoReach(in: app)
    }

    /// The picker also closes when the app goes to the background. Nobody has decided anything then.
    @MainActor func testLeavingTheAppIsNoDecision() {
        let app = launchWithOpenPicker()
        leave(app)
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
        scroll(downTo: large.buttons["startSession"], in: large)
        capture("en-light-today-reached-unknown-largest-text")
    }

    /// Session and plan have to agree with a real clock, also after the app was in the background.
    @MainActor func testCountdowns() {
        let app = launch(scene: "session", extra: ["-doing", "tidyUp"])
        let countdowns = [app.staticTexts["status"], app.any("planCountdown")]
        settle(app)
        capture("en-light-today-session-with-plan")
        let starts = countdowns.map { read($0) }
        XCTAssertTrue(starts.allSatisfy { $0.seconds > 0 })

        func expectToAgree(line: UInt = #line) {
            for (countdown, start) in zip(countdowns, starts) {
                let now = read(countdown), passed = Double(start.seconds - now.seconds)
                // One second for rounding, and one for a countdown that is about to be drawn.
                XCTAssertGreaterThanOrEqual(passed, now.before.timeIntervalSince(start.after) - 2, countdown.label, line: line)
                XCTAssertLessThanOrEqual(passed, now.after.timeIntervalSince(start.before) + 2, countdown.label, line: line)
            }
        }
        for _ in 0..<5 { settle(app) }
        expectToAgree()
        leave(app)
        for _ in 0..<5 { settle(app) }
        app.activate()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 10))
        expectToAgree()

        // The other tab stops them, and nobody should notice.
        app.tabBars.buttons["To-Dos"].tap()
        for _ in 0..<5 { settle(app) }
        app.tabBars.buttons["Today"].tap()
        XCTAssertTrue(countdowns[1].waitForExistence(timeout: 5))
        expectToAgree()
        // Once more, or a countdown that is drawn once and then stands still would pass.
        for _ in 0..<5 { settle(app) }
        expectToAgree()

        settle(launch(scene: "pause", language: "de", appearance: "dark", extra: ["-doing", "tidyUp"]))
        capture("de-dark-today-pause-with-plan")

        // The audit can't tell whether a countdown is clipped, because VoiceOver reads it in words.
        let large = launch(scene: "pause", language: "de", appearance: "dark", extra: largestText + ["-doing", "tidyUp"])
        settle(large)
        capture("de-dark-today-pause-with-plan-largest-text")
        scroll(downTo: large.buttons["finish"], in: large)
        capture("de-dark-today-pause-with-plan-largest-text-end")
    }

    /// What a countdown shows, and between which moments it did. On a slow Mac, reading alone once took four seconds.
    @MainActor private func read(_ countdown: XCUIElement) -> (seconds: Int, before: Date, after: Date) {
        let before = Date.now
        return (secondsLeft(countdown), before, .now)
    }

    /// Reads "5 minutes, 54 seconds", which is what VoiceOver says.
    @MainActor private func secondsLeft(_ countdown: XCUIElement) -> Int {
        countdown.label.matches(of: #/(\d+)\s(minute|second)/#).reduce(0) { sum, match in
            sum + (Int(match.1) ?? 0) * (match.2 == "minute" ? 60 : 1)
        }
    }

    /// Waits for the end that the countdown promises, and checks that it comes on time.
    @MainActor private func expect(_ status: XCUIElement, toBecome text: String, line: UInt = #line) {
        let start = Date.now
        let left = secondsLeft(status)
        XCTAssertGreaterThan(left, 0, status.label, line: line)
        XCTAssertTrue(status.waitForLabel(containing: text, timeout: 90), "Still shows: \(status.label)", line: line)
        XCTAssertEqual(Date.now.timeIntervalSince(start), Double(left), accuracy: 5, line: line)
    }

    /// Whoever still looks at Aufblick when the session is over sees the night come by itself.
    @MainActor func testSessionEnds() {
        let app = launch(scene: "closing", appearance: "system")
        let status = app.staticTexts["status"]
        XCTAssertTrue(status.label.contains("Your Session Is Running"))
        expect(status, toBecome: "Time for a Break")
        XCTAssertTrue(app.buttons["Use Emergency Pass"].exists)
        settle(app)
        capture("en-dark-today-after-session")
    }

    /// The screen has to turn back to day by itself when the break is over.
    @MainActor func testBreakEnds() {
        let app = launch(scene: "waking", reached: "example", appearance: "system")
        let status = app.staticTexts["status"]
        XCTAssertTrue(status.label.contains("Time for a Break"))
        XCTAssertFalse(app.any("reached").exists)
        expect(status, toBecome: "Look Up for a Moment")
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
        try audit(app, inSheet: "How Long?")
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

    @MainActor private func openList(toDos: String) -> XCUIApplication {
        let app = launch(scene: "ready", toDos: toDos)
        app.tabBars.buttons["To-Dos"].tap()
        XCTAssertTrue(app.any("addToDo").waitForExistence(timeout: 5))
        return app
    }
}
