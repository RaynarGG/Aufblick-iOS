import XCTest

/// Days in a row on which something was finished: in the tab with the habits and in the celebration on Today.
final class StreakTests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    @MainActor func testAnythingFinishedLetsItGrow() {
        let app = openHabits("few", streak: "3")
        let streak = app.any("streak"), days = app.descendants(matching: .any).matching(identifier: "streakDay")
        // Today is open and doesn't end it.
        XCTAssertTrue(streak.label.hasPrefix("3 days in a row"), streak.label)
        XCTAssertTrue(streak.label.hasSuffix("Longest streak: 5 days"), streak.label)
        XCTAssertEqual(days.count, 7)
        XCTAssertEqual(days.element(boundBy: 6).value as? String, "empty")
        XCTAssertEqual(days.element(boundBy: 5).value as? String, "done")
        XCTAssertEqual(days.element(boundBy: 2).value as? String, "empty")
        app.buttons["Check off Read ten pages"].tap()
        XCTAssertTrue(streak.waitForLabel(containing: "4 days in a row"))
        XCTAssertEqual(days.element(boundBy: 6).value as? String, "done")
        settle(app)
        capture("en-light-habits-streak")
        // Taken back on the same day, the day goes too.
        app.buttons["Reopen Read ten pages"].tap()
        XCTAssertTrue(streak.waitForLabel(containing: "3 days in a row"))

        // A to-do counts just as well, and what comes after it changes nothing.
        app.tabBars.buttons["To-Dos"].tap()
        app.buttons["Check off Call the dentist"].tap()
        XCTAssertTrue(app.buttons["Call the dentist"].waitForNonExistence(timeout: 5))
        app.tabBars.buttons["Habits"].tap()
        XCTAssertTrue(streak.waitForLabel(containing: "4 days in a row"))
        app.buttons["Check off Read ten pages"].tap()
        XCTAssertTrue(app.buttons["Reopen Read ten pages"].waitForExistence(timeout: 5))
        XCTAssertTrue(streak.label.hasPrefix("4 days in a row"), streak.label)
    }

    /// Only after the first thing of the day.
    @MainActor func testTheCelebration() {
        let app = launch(
            scene: "ready", toDos: "few", language: "de", extra: ["-streak", "3", "-doing", "tidyUp"])
        let status = app.staticTexts["status"]
        app.buttons["finish"].tap()
        XCTAssertTrue(status.waitForLabel(containing: "4 Tage in Folge"))
        settle(app)
        capture("de-light-today-streak")
        app.buttons["Zahnarzt anrufen abhaken"].tap()
        XCTAssertTrue(status.waitForLabel(containing: "Zahnarzt anrufen"))
        XCTAssertFalse(status.label.contains("in Folge"))
    }

    /// During the break, too, because that's when most people do something else.
    @MainActor func testTheCelebrationDuringTheBreak() {
        let app = launch(scene: "pause", language: "de", appearance: "system", extra: ["-streak", "3", "-doing", "tidyUp"])
        app.buttons["finish"].tap()
        XCTAssertTrue(app.staticTexts["status"].waitForLabel(containing: "4 Tage in Folge"))
        settle(app)
        capture("de-night-today-streak")
    }

    /// Without a streak, the tab says how one begins, and nothing about an earlier end.
    @MainActor func testTheFirstDay() {
        let app = openHabits("few", streak: "0")
        let streak = app.any("streak")
        XCTAssertTrue(streak.label.hasPrefix("Ready for a streak?"), streak.label)
        XCTAssertFalse(streak.label.contains("Longest"))
        capture("en-light-habits-no-streak")
        app.buttons["Check off Read ten pages"].tap()
        XCTAssertTrue(streak.waitForLabel(containing: "Day 1 of your streak"))
    }

    @MainActor func testTheStreakSurvivesARestart() {
        let app = openHabits("few", streak: "newFile")
        app.buttons["Check off Read ten pages"].tap()
        XCTAssertTrue(app.any("streak").waitForLabel(containing: "Day 1"))
        app.terminate()
        let streak = openHabits("few", streak: "file").any("streak")
        XCTAssertTrue(streak.label.hasPrefix("Day 1 of your streak"), streak.label)
    }

    /// An unknown streak isn't one that is over.
    @MainActor func testTheStreakCannotBeOpened() {
        let app = openHabits("few", streak: "broken")
        XCTAssertTrue(app.any("streakNotice").waitForLabel(containing: "still there"))
        XCTAssertFalse(app.any("streak").exists)
        capture("en-light-habits-streak-unreadable")
    }

    @MainActor func testStreakWithLargestText() {
        let app = openHabits("many", streak: "3", language: "de", appearance: "dark", extra: largestText)
        capture("de-dark-streak-largest-text")
        XCTAssertTrue(app.any("streak").exists)
        let today = launch(scene: "ready", language: "de", extra: largestText + ["-streak", "3", "-doing", "tidyUp"])
        scroll(downTo: today.buttons["finish"], in: today)
        today.buttons["finish"].tap()
        XCTAssertTrue(today.staticTexts["status"].waitForLabel(containing: "4 Tage in Folge"))
        settle(today)
        capture("de-light-today-streak-largest-text")
    }

    @MainActor func testAuditingTheStreak() throws {
        // Shows everything the audits find in one run.
        continueAfterFailure = true
        try audit(openHabits("one", streak: "3"), hasTextInBar: true)
    }

    @MainActor private func openHabits(
        _ habits: String, streak: String, language: String = "en", appearance: String = "light", extra: [String] = []
    ) -> XCUIApplication {
        let app = launch(
            scene: "ready", toDos: "few", habits: habits, language: language, appearance: appearance,
            extra: extra + ["-streak", streak])
        app.tabBars.buttons[language == "de" ? "Gewohnheiten" : "Habits"].tap()
        XCTAssertTrue(app.any("addHabit").waitForExistence(timeout: 5))
        return app
    }
}
