import XCTest

/// "Afterwards I'll …": what someone chooses on the way into the apps, and what becomes of it.
final class AfterwardsTests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    /// Two to-dos and one idea are on offer, and nothing is chosen. The choice waits on Today until the session is over.
    @MainActor func testChoosingSomethingForAfterwards() throws {
        let app = launch(scene: "ready", toDos: "many")
        openPicker(in: app)
        let answers = app.buttons.matching(identifier: "afterwards"), later = app.buttons["decideLater"]
        XCTAssertEqual(answers.count, 3)
        XCTAssertEqual(answers.element(boundBy: 0).label, "Call the dentist")
        XCTAssertEqual(answers.element(boundBy: 1).label, "Water the plants")
        XCTAssertTrue(later.isSelected)
        expectEverythingInSight(in: app)
        capture("en-light-session-picker-decide-later")

        answers.element(boundBy: 2).tap()
        XCTAssertTrue(answers.element(boundBy: 2).isSelected)
        XCTAssertFalse(later.isSelected)
        // Nobody is held to it.
        later.tap()
        XCTAssertTrue(later.isSelected)
        answers.element(boundBy: 1).tap()
        XCTAssertTrue(answers.element(boundBy: 1).isSelected)
        capture("en-light-session-picker-afterwards")

        app.buttons["confirmSession"].tap()
        XCTAssertTrue(app.staticTexts["status"].waitForLabel(containing: "Your Session Is Running"))
        XCTAssertTrue(app.staticTexts["Afterwards"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Water the plants"].exists)
        XCTAssertFalse(app.buttons["finish"].exists)
        app.swipeDown()
        settle(app)
        capture("en-light-today-session-afterwards")
        try audit(app)
    }

    /// One tap on the button stays enough, and then Today looks as it always does during a session.
    @MainActor func testDecidingLater() {
        let app = launch(scene: "ready", toDos: "few")
        openPicker(in: app)
        app.buttons["confirmSession"].tap()
        XCTAssertTrue(app.staticTexts["status"].waitForLabel(containing: "Your Session Is Running"))
        XCTAssertFalse(app.staticTexts["Afterwards"].exists)
        XCTAssertEqual(app.buttons.matching(identifier: "start").count, 1)
    }

    /// Someone picked this one, so it's the plan. It can be done on Today, and is checked off in the list then.
    @MainActor func testDoingAPickedToDo() {
        let app = launch(scene: "ready", toDos: "few")
        openPicker(in: app)
        app.buttons.matching(identifier: "afterwards").firstMatch.tap()
        app.buttons["confirmSession"].tap()
        let start = app.buttons["startPlan"], finish = app.buttons["finish"], title = app.staticTexts["Call the dentist"]
        XCTAssertTrue(start.waitForExistence(timeout: 5))
        XCTAssertTrue(title.exists)
        app.swipeDown()
        settle(app)
        start.tap()
        XCTAssertTrue(finish.waitForExistence(timeout: 5))
        XCTAssertTrue(title.exists)
        finish.tap()
        XCTAssertTrue(finish.waitForNonExistence(timeout: 5))
        XCTAssertFalse(title.exists)
        XCTAssertTrue(app.buttons["Water the plants"].isSelected)
        XCTAssertTrue(app.staticTexts["Done today: 1"].exists)
        app.tabBars.buttons["To-Dos"].tap()
        XCTAssertTrue(app.any("Done (1)").waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["Call the dentist"].exists)
    }

    /// The other way round: checking it off in the list ends the plan. Any other one stays between the user and the list.
    @MainActor func testCheckingOffAPickedToDo() {
        let app = launch(scene: "ready", toDos: "many", extra: ["-doing", "toDo"])
        let status = app.staticTexts["status"], finish = app.buttons["finish"]
        XCTAssertTrue(app.staticTexts["Call the dentist"].exists)
        capture("en-light-today-picked-todo")
        for (toDo, isPicked) in [("Water the plants", false), ("Call the dentist", true)] {
            app.tabBars.buttons["To-Dos"].tap()
            XCTAssertTrue(app.buttons["Check off \(toDo)"].waitForExistence(timeout: 5))
            app.buttons["Check off \(toDo)"].tap()
            XCTAssertTrue(app.buttons[toDo].waitForNonExistence(timeout: 5))
            app.tabBars.buttons["Today"].tap()
            XCTAssertTrue(status.waitForExistence(timeout: 5))
            settle(app)
            XCTAssertEqual(status.label.contains(toDo), isPicked, status.label)
            XCTAssertEqual(finish.exists, !isPicked)
        }
        XCTAssertTrue(app.staticTexts["Done today: 2"].exists)
        XCTAssertEqual(app.buttons.matching(identifier: "start").count, 1)
        capture("en-light-today-picked-todo-checked-off")
    }

    /// The countdown neither runs during the session nor by itself after it.
    @MainActor func testTheCountdownWaitsForTheUser() {
        let app = launch(
            scene: "closing", language: "de", appearance: "dark", extra: ["-afterwards", "tidyUp"])
        let status = app.staticTexts["status"], start = app.buttons["startPlan"], countdown = app.any("planCountdown")
        XCTAssertTrue(status.label.contains("Deine Sitzung läuft"))
        XCTAssertTrue(app.staticTexts["Danach"].exists)
        XCTAssertTrue(start.exists)
        XCTAssertFalse(countdown.exists)
        capture("de-dark-today-session-afterwards")

        XCTAssertTrue(status.waitForLabel(containing: "Zeit für eine Pause", timeout: 90))
        XCTAssertTrue(app.staticTexts["Dein Vorhaben"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.staticTexts["Danach"].exists)
        XCTAssertFalse(countdown.exists)
        settle(app)
        capture("de-dark-today-pause-afterwards")
        start.tap()
        XCTAssertTrue(countdown.waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["finish"].exists)
    }

    /// Whoever is doing something already takes it along, unless they say otherwise.
    @MainActor func testWhatIsUnderWayIsChosenAlready() {
        let app = launch(scene: "ready", toDos: "few", extra: ["-doing", "tidyUp"])
        XCTAssertTrue(app.any("planCountdown").exists)
        openPicker(in: app)
        let first = app.buttons.matching(identifier: "afterwards").firstMatch
        XCTAssertEqual(first.label, "Tidy Up for 10 Minutes")
        XCTAssertTrue(first.isSelected)
        XCTAssertFalse(app.buttons["decideLater"].isSelected)
        app.buttons["confirmSession"].tap()
        XCTAssertTrue(app.staticTexts["Afterwards"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.any("planCountdown").exists)
    }

    /// Undo means that nothing has happened, so the plan is back as well.
    @MainActor func testUndoingTheDeletionOfAPlannedToDo() {
        let app = launch(scene: "ready", toDos: "few")
        openPicker(in: app)
        app.buttons.matching(identifier: "afterwards").firstMatch.tap()
        app.buttons["confirmSession"].tap()
        XCTAssertTrue(app.staticTexts["Afterwards"].waitForExistence(timeout: 5))

        app.tabBars.buttons["To-Dos"].tap()
        let toDo = app.buttons["Call the dentist"]
        XCTAssertTrue(toDo.waitForExistence(timeout: 5))
        toDo.swipeLeft()
        if app.buttons["Delete"].waitForExistence(timeout: 2) { app.buttons["Delete"].tap() }
        XCTAssertTrue(toDo.waitForNonExistence(timeout: 5))
        app.buttons["undoDelete"].tap()
        XCTAssertTrue(toDo.waitForExistence(timeout: 5))
        app.tabBars.buttons["Today"].tap()
        XCTAssertTrue(app.staticTexts["Afterwards"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Call the dentist"].exists)
    }

    /// With the app someone reached for, there's the most to show. German has the longest texts.
    @MainActor func testEverythingFitsInGermanAndDark() {
        let app = launch(scene: "ready", toDos: "many", reached: "example", language: "de", appearance: "dark")
        openPicker(in: app)
        app.buttons.matching(identifier: "afterwards").firstMatch.tap()
        settle(app)
        capture("de-dark-session-picker-afterwards")
        expectEverythingInSight(in: app)
    }

    /// The lengths and the button come first. Everything else is below, and can be reached and chosen.
    @MainActor func testChoosingWithLargestText() {
        for appearance in ["light", "dark"] {
            let app = launch(
                scene: "ready", toDos: "few", language: "de", appearance: appearance, extra: largestText)
            openPicker(in: app)
            let note = app.staticTexts["breakNote"], confirm = app.buttons["confirmSession"]
            let length = app.buttons.matching(NSPredicate(format: "label BEGINSWITH '5' AND label ENDSWITH 'Min.'")).firstMatch
            XCTAssertTrue(length.isSelected)
            XCTAssertLessThanOrEqual(length.frame.maxY, note.frame.minY)
            XCTAssertTrue(app.windows.firstMatch.frame.contains(confirm.frame))

            let first = app.buttons.matching(identifier: "afterwards").firstMatch, later = app.buttons["decideLater"]
            scroll(to: first, above: note, in: app)
            first.tap()
            settle(app)
            XCTAssertTrue(first.isSelected)
            capture("de-\(appearance)-session-picker-afterwards-largest-text")
            scroll(to: later, above: note, in: app)
            capture("de-\(appearance)-session-picker-afterwards-largest-text-end")
            XCTAssertFalse(later.isSelected)
            confirm.tap()
            XCTAssertTrue(app.staticTexts["Danach"].waitForExistence(timeout: 5))
            app.swipeUp()
            settle(app)
            capture("de-\(appearance)-today-session-afterwards-largest-text")
        }
    }

    // MARK: Helpers

    @MainActor private func openPicker(in app: XCUIApplication, line: UInt = #line) {
        scroll(downTo: app.buttons["startSession"], in: app)
        app.buttons["startSession"].tap()
        XCTAssertTrue(app.buttons["confirmSession"].waitForExistence(timeout: 5), line: line)
        settle(app)
    }

    /// Without scrolling: all lengths, all answers, what follows and the button.
    @MainActor private func expectEverythingInSight(in app: XCUIApplication, line: UInt = #line) {
        let note = app.staticTexts["breakNote"], answers = app.buttons.matching(identifier: "afterwards")
        let lengths = app.buttons.matching(NSPredicate(format: "label MATCHES '(2|5|10|15|30).[Mm]in\\\\.?'"))
        XCTAssertEqual(lengths.count, 5, line: line)
        XCTAssertLessThan(lengths.element(boundBy: 4).frame.maxY, answers.firstMatch.frame.minY, line: line)
        XCTAssertLessThanOrEqual(app.buttons["decideLater"].frame.maxY, note.frame.minY, line: line)
        XCTAssertLessThanOrEqual(note.frame.maxY, app.buttons["confirmSession"].frame.minY, line: line)
        XCTAssertTrue(app.buttons["confirmSession"].isHittable, line: line)
    }

    /// Until the whole row is between the bar and what follows. A drag can carry it too far, and then a tap hits the bar.
    /// The finger starts beside the answers and moves at once, or it would press one of them.
    @MainActor private func scroll(to row: XCUIElement, above note: XCUIElement, in app: XCUIApplication) {
        let bar = app.navigationBars["Wie lange?"]
        func drag(from start: CGFloat, to end: CGFloat) {
            app.coordinate(withNormalizedOffset: CGVector(dx: 0.02, dy: start))
                .press(forDuration: 0, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.02, dy: end)))
            settle(app)
        }
        for _ in 0..<20 {
            if row.frame.maxY > note.frame.minY {
                drag(from: 0.4, to: 0.25)
            } else if row.frame.minY < bar.frame.maxY {
                drag(from: 0.25, to: 0.32)
            } else {
                break
            }
        }
        XCTAssertLessThanOrEqual(row.frame.maxY, note.frame.minY)
        XCTAssertGreaterThanOrEqual(row.frame.minY, bar.frame.maxY)
    }
}
