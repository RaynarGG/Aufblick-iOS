import XCTest

/// The tab with the user's own habits, the page of one of them, and the one that Today offers.
final class HabitTests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    // MARK: The list

    @MainActor func testTheHabits() throws {
        let app = openHabits("many")
        capture("en-light-habits")
        // Three are meant for today, one isn't, and that one has no circle.
        XCTAssertEqual(rows(in: app).count, 4)
        XCTAssertEqual(app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Check off '")).count, 3)
        XCTAssertLessThan(app.staticTexts["On Other Days"].frame.minY, habit("Call Grandma", in: app).frame.minY)

        // What is done stays in its place, and a second tap takes it back.
        let place = habit("Read ten pages", in: app).frame.minY
        app.buttons["Check off Read ten pages"].tap()
        let reopen = app.buttons["Reopen Read ten pages"]
        XCTAssertTrue(reopen.waitForExistence(timeout: 5))
        XCTAssertEqual(habit("Read ten pages", in: app).frame.minY, place, accuracy: 1)
        capture("en-light-habits-done")
        reopen.tap()
        XCTAssertTrue(app.buttons["Check off Read ten pages"].waitForExistence(timeout: 5))

        // Writing adds one for every day.
        app.any("addHabit").tap()
        app.any("addHabit").typeText("Stretch\n")
        XCTAssertTrue(app.buttons["Check off Stretch"].waitForExistence(timeout: 5))
        app.any("addHabit").typeText("\n")
        XCTAssertTrue(app.keyboards.element.waitForNonExistence(timeout: 5))

        delete(habit("Put the phone away", in: app), in: app)
        app.buttons["undoDeleteHabit"].tap()
        XCTAssertTrue(habit("Put the phone away", in: app).waitForExistence(timeout: 5))
        XCTAssertLessThan(habit("Put the phone away", in: app).frame.minY, habit("Go for a run", in: app).frame.minY)
    }

    /// Nobody gets a habit they didn't say yes to.
    @MainActor func testSuggestionsOnlyFillTheField() {
        let app = openHabits("empty", language: "de", appearance: "dark")
        capture("de-dark-habits-empty")
        let suggestion = app.buttons["Zehn Seiten lesen"], field = app.any("addHabit")
        XCTAssertEqual(app.buttons.matching(identifier: "suggestion").count, 3)
        suggestion.tap()
        XCTAssertTrue(app.keyboards.element.waitForExistence(timeout: 5))
        XCTAssertEqual(field.value as? String, "Zehn Seiten lesen")
        capture("de-dark-habits-suggestion")
        XCTAssertEqual(rows(in: app).count, 0)

        // Leaving isn't a yes either.
        leave(app)
        app.activate()
        app.tabBars.buttons["Gewohnheiten"].tap()
        XCTAssertTrue(suggestion.waitForExistence(timeout: 5))
        XCTAssertEqual(rows(in: app).count, 0)

        suggestion.tap()
        XCTAssertTrue(app.keyboards.element.waitForExistence(timeout: 5))
        field.typeText("\n")
        XCTAssertTrue(app.buttons["Zehn Seiten lesen abhaken"].waitForExistence(timeout: 5))
        XCTAssertEqual(rows(in: app).count, 1)
        XCTAssertFalse(suggestion.exists && suggestion.identifier == "suggestion")
    }

    // MARK: The page of a habit

    @MainActor func testThePageOfAHabit() {
        let app = openHabits("many")
        habit("Read ten pages", in: app).tap()
        let done = app.buttons["doneToday"], streak = app.staticTexts["habitStreak"]
        XCTAssertTrue(done.waitForExistence(timeout: 5))
        settle(app)
        capture("en-light-habit")
        // Five days in a row up to yesterday. Today doesn't end that.
        XCTAssertEqual(streak.label, "5 times in a row")
        done.tap()
        XCTAssertTrue(streak.waitForLabel(containing: "6 times in a row"))
        XCTAssertTrue(done.isSelected)

        scroll(downTo: app.any("calendarToday"), in: app)
        XCTAssertEqual(app.any("calendarToday").value as? String, "done")
        capture("en-light-habit-calendar")
        let month = app.staticTexts["month"], current = month.label
        XCTAssertFalse(app.buttons["Next Month"].isEnabled)
        app.buttons["Previous Month"].tap()
        XCTAssertTrue(month.waitForLabel(otherThan: current, timeout: 5))
        XCTAssertFalse(app.any("calendarToday").exists)
        capture("en-light-habit-month-before")
        app.buttons["Next Month"].tap()
        XCTAssertTrue(month.waitForLabel(containing: current))

        // Every day but one can be taken away.
        app.swipeDown()
        settle(app)
        let days = ["Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday", "Sunday"].map { app.buttons[$0] }
        days.forEach { $0.tap() }
        XCTAssertEqual(days.map(\.isSelected), [false, false, false, false, false, false, true])
        // The past stays as it was.
        XCTAssertEqual(streak.label, "6 times in a row")

        let name = app.any("habitName")
        name.tap()
        app.any("editHabitName").typeText(" a day\n")
        XCTAssertTrue(app.keyboards.element.waitForNonExistence(timeout: 5))
        scroll(downTo: app.buttons["deleteHabit"], in: app)
        app.buttons["deleteHabit"].tap()
        let undo = app.buttons["undoDeleteHabit"]
        XCTAssertTrue(undo.waitForExistence(timeout: 5))
        XCTAssertEqual(rows(in: app).count, 3)
        undo.tap()
        XCTAssertTrue(habit("Read ten pages a day", in: app).waitForExistence(timeout: 5))
    }

    /// Done on a day it isn't meant for is done as well.
    @MainActor func testDoneOnAnotherDay() {
        let app = openHabits("many", language: "de", appearance: "dark")
        habit("Oma anrufen", in: app).tap()
        let done = app.buttons["doneToday"]
        XCTAssertTrue(done.waitForExistence(timeout: 5))
        done.tap()
        XCTAssertTrue(app.staticTexts["habitStreak"].waitForLabel(containing: "Deine Serie hat begonnen."))
        settle(app)
        capture("de-dark-habit-other-day")
        // Done anyway, so its row has a circle too, and not only a paler text.
        app.navigationBars.buttons.firstMatch.tap()
        XCTAssertTrue(app.buttons["Oma anrufen wieder öffnen"].waitForExistence(timeout: 5))
    }

    // MARK: On Today

    @MainActor func testOneHabitAmongTheThreeRows() {
        let app = launch(scene: "ready", toDos: "few", habits: "many")
        let row = app.buttons["habit"], start = app.buttons["start"], finish = app.buttons["finish"]
        XCTAssertEqual(row.label, "Read ten pages")
        XCTAssertEqual(app.buttons.matching(identifier: "habit").count, 1)
        XCTAssertEqual(app.buttons.matching(identifier: "idea").count, 2)
        // The first to-do stays above it.
        XCTAssertTrue(app.buttons["firstToDo"].isSelected)
        XCTAssertLessThan(app.buttons["firstToDo"].frame.minY, row.frame.minY)
        scroll(downTo: row, in: app)
        row.tap()
        XCTAssertTrue(row.waitForLabel(containing: "One of your habits"))
        XCTAssertFalse(app.buttons["moreAboutIdea"].exists)
        capture("en-light-today-habit")
        scroll(downTo: start, in: app)
        start.tap()
        XCTAssertTrue(finish.waitForExistence(timeout: 5))
        settle(app)
        capture("en-light-today-habit-plan")
        finish.tap()
        XCTAssertTrue(app.staticTexts["status"].waitForLabel(containing: "Read ten pages"))
        XCTAssertTrue(app.staticTexts["Done today: 1"].exists)
        // The next one takes its place, and its circle checks it off right away.
        XCTAssertTrue(row.waitForLabel(containing: "Put the phone away"))
        let check = app.buttons["Check off Put the phone away at night"]
        scroll(downTo: check, in: app)
        check.tap()
        XCTAssertTrue(app.staticTexts["status"].waitForLabel(containing: "Put the phone away"))
        XCTAssertTrue(row.waitForLabel(containing: "Go for a run"))

        app.tabBars.buttons["Habits"].tap()
        XCTAssertTrue(app.buttons["Reopen Read ten pages"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["Reopen Put the phone away at night"].exists)
    }

    /// Whoever comes back from the shield lands on Today, and the next visit brings the next habit.
    @MainActor func testTheNextVisitBringsTheNextHabit() {
        let app = openHabits("many")
        leave(app)
        app.activate()
        let row = app.buttons["habit"]
        XCTAssertTrue(row.waitForExistence(timeout: 10))
        XCTAssertEqual(row.label.contains("Put the phone away"), true, row.label)
        // Without a to-do, it's the first row, open and with the button, just as the shield names it.
        XCTAssertTrue(row.isSelected)
        capture("en-light-today-habit-first")
    }

    @MainActor func testAHabitForAfterwards() {
        let app = launch(scene: "ready", toDos: "few", habits: "few", language: "de", appearance: "dark")
        scroll(downTo: app.buttons["startSession"], in: app)
        app.buttons["startSession"].tap()
        let offers = app.buttons.matching(identifier: "afterwards")
        XCTAssertTrue(offers.firstMatch.waitForExistence(timeout: 5))
        XCTAssertEqual(offers.element(boundBy: 0).label, "Zahnarzt anrufen")
        XCTAssertEqual(offers.element(boundBy: 1).label, "Zehn Seiten lesen")
        XCTAssertEqual(offers.count, 3)
        offers.element(boundBy: 1).tap()
        settle(app)
        capture("de-dark-session-picker-habit")
        app.buttons["confirmSession"].tap()
        XCTAssertTrue(app.buttons["startPlan"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.staticTexts["Zehn Seiten lesen"].exists)
    }

    // MARK: Nothing gets lost

    @MainActor func testTheHabitsSurviveARestart() {
        let app = openHabits("newFile")
        app.any("addHabit").tap()
        app.any("addHabit").typeText("Stretch\n")
        app.buttons["Check off Stretch"].tap()
        XCTAssertTrue(app.buttons["Reopen Stretch"].waitForExistence(timeout: 5))
        // Leaving saves what was only written.
        app.any("addHabit").typeText("Swim")
        leave(app)
        sleep(1)
        app.terminate()
        let again = openHabits("file")
        XCTAssertTrue(again.buttons["Reopen Stretch"].waitForExistence(timeout: 5))
        XCTAssertTrue(again.buttons["Check off Swim"].exists)
    }

    /// Like with the to-dos: nobody should think that their habits are gone.
    @MainActor func testTheHabitsCannotBeOpenedAtFirst() throws {
        let app = launch(scene: "ready", habits: "locked")
        // Today still knows whose turn it is.
        XCTAssertEqual(app.buttons["habit"].label.contains("Read ten pages"), true)
        app.buttons["Check off Read ten pages"].tap()
        XCTAssertTrue(app.staticTexts["status"].waitForLabel(containing: "Read ten pages"))

        app.tabBars.buttons["Habits"].tap()
        let notice = app.any("habitNotice")
        XCTAssertTrue(notice.waitForLabel(containing: "still there"))
        XCTAssertFalse(app.buttons["suggestion"].exists)
        app.any("addHabit").tap()
        app.any("addHabit").typeText("Stretch\n")
        XCTAssertTrue(app.buttons["Check off Stretch"].waitForExistence(timeout: 5))
        capture("en-light-habits-unreadable")
        leave(app)
        app.activate()
        app.tabBars.buttons["Habits"].tap()
        XCTAssertTrue(app.buttons["Reopen Read ten pages"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["Check off Stretch"].exists)
        XCTAssertFalse(notice.exists)
    }

    @MainActor func testSaysSoWhenTheHabitsCannotBeSaved() {
        let app = openHabits("full")
        XCTAssertFalse(app.any("habitNotice").exists)
        app.buttons["Check off Read ten pages"].tap()
        XCTAssertTrue(app.any("habitNotice").waitForLabel(containing: "can’t be saved"))
    }

    @MainActor func testSavesAsSoonAsThereIsRoomAgain() {
        let app = openHabits("fullAtFirst")
        app.buttons["Check off Read ten pages"].tap()
        let notice = app.any("habitNotice")
        XCTAssertTrue(notice.waitForLabel(containing: "can’t be saved"))
        leave(app)
        app.activate()
        app.tabBars.buttons["Habits"].tap()
        XCTAssertTrue(notice.waitForNonExistence(timeout: 10))
        XCTAssertTrue(app.buttons["Reopen Read ten pages"].exists)
    }

    // MARK: For everyone

    @MainActor func testHabitsWithLargestText() {
        for (habits, appearance) in [("empty", "light"), ("many", "dark")] {
            let app = openHabits(habits, language: "de", appearance: appearance, extra: largestText)
            capture("de-\(appearance)-habits-largest-text-\(habits)")
        }
        let app = openHabits("many", language: "de", extra: largestText)
        scroll(downTo: habit("Zehn Seiten lesen", in: app), in: app)
        habit("Zehn Seiten lesen", in: app).tap()
        XCTAssertTrue(app.buttons["doneToday"].waitForExistence(timeout: 5))
        settle(app)
        capture("de-light-habit-largest-text-1")
        scroll(downTo: app.buttons["Sonntag"], in: app)
        capture("de-light-habit-largest-text-2")
        scroll(downTo: app.any("calendarToday"), in: app)
        capture("de-light-habit-largest-text-3")
        scroll(downTo: app.buttons["deleteHabit"], in: app)
        capture("de-light-habit-largest-text-4")
    }

    @MainActor func testTodayWithAHabitAndLargestText() {
        let app = launch(scene: "ready", habits: "many", language: "de", extra: largestText)
        scroll(downTo: app.buttons["start"], in: app)
        capture("de-light-today-largest-text-habit")
    }

    @MainActor func testAuditingTheHabits() throws {
        // Shows everything the audits find in one run.
        continueAfterFailure = true
        // Only one, because a list drops the rows that larger text pushes off the screen.
        try audit(openHabits("one"), hasTextInBar: true)
        try audit(openHabits("empty"), hasTextInBar: true)
        try audit(launch(scene: "ready", habits: "few"))
    }

    @MainActor func testAuditingAHabit() throws {
        continueAfterFailure = true
        let app = openHabits("few")
        habit("Read ten pages", in: app).tap()
        XCTAssertTrue(app.buttons["doneToday"].waitForExistence(timeout: 5))
        settle(app)
        try audit(app, hasTextInBar: true)
        scroll(downTo: app.buttons["deleteHabit"], in: app)
        try audit(app, hasTextInBar: true)
    }

    @MainActor private func rows(in app: XCUIApplication) -> XCUIElementQuery { app.buttons.matching(identifier: "openHabit") }

    /// With its weekdays behind it, if it isn't for every day.
    @MainActor private func habit(_ name: String, in app: XCUIApplication) -> XCUIElement {
        rows(in: app).matching(NSPredicate(format: "label BEGINSWITH %@", name)).firstMatch
    }

    @MainActor private func openHabits(
        _ habits: String, language: String = "en", appearance: String = "light", extra: [String] = []
    ) -> XCUIApplication {
        let app = launch(scene: "ready", habits: habits, language: language, appearance: appearance, extra: extra)
        app.tabBars.buttons[language == "de" ? "Gewohnheiten" : "Habits"].tap()
        XCTAssertTrue(app.any("addHabit").waitForExistence(timeout: 5))
        return app
    }
}
