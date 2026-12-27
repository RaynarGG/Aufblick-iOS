import XCTest

/// Opens the settings in every state. Budgets start at 45 minutes, and 15 of them are used already.
final class SettingsTests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    @MainActor func testChangingTheBudget() throws {
        // Shows everything the audits find in one run.
        continueAfterFailure = true
        let app = openSettings(launch(scene: "ready"))
        let note = app.staticTexts["settingsNote"]
        XCTAssertTrue(note.label.contains("in total each day"))
        XCTAssertTrue(app.buttons["Change Protected Apps"].isEnabled)
        capture("en-light-settings")
        try audit(app, inSheet: "Settings")

        // Someone who goes too far sees it before it counts.
        for _ in 0..<5 { stepper(app, "Decrement").tap() }
        XCTAssertTrue(note.label.contains("in total each day"))
        stepper(app, "Decrement").tap()
        XCTAssertTrue(note.waitForLabel(containing: "already used 15"))
        settle(app)
        capture("en-light-settings-budget-ends-today")
        // It doesn't go below the smallest budget, or the steps back up wouldn't end at 60.
        stepper(app, "Decrement").tap()
        for _ in 0..<9 { stepper(app, "Increment").tap() }
        XCTAssertTrue(note.waitForLabel(containing: "in total each day"))

        for (page, name) in [("How It Works", "how-it-works"), ("Privacy", "privacy")] {
            app.buttons[page].tap()
            XCTAssertTrue(app.navigationBars[page].waitForExistence(timeout: 5))
            settle(app)
            capture("en-light-\(name)")
            try audit(app, inSheet: page)
            app.navigationBars[page].buttons.firstMatch.tap()
            XCTAssertTrue(app.navigationBars["Settings"].waitForExistence(timeout: 5))
        }
        app.buttons["Done"].tap()
        expectBudget(60, in: app)
    }

    /// Swiping the settings away and leaving the app close them too. Whoever comes back from the shield lands on Today.
    @MainActor func testEveryWayOutKeepsTheBudget() {
        let app = launch(scene: "ready")
        app.swipeUp()
        openSettings(app)
        stepper(app, "Increment").doubleTap()
        swipeDownSheet(titled: "Settings", in: app)
        expectBudget(55, in: app)

        openSettings(app)
        stepper(app, "Increment").tap()
        app.buttons["Privacy"].tap()
        XCTAssertTrue(app.navigationBars["Privacy"].waitForExistence(timeout: 5))
        XCUIDevice.shared.press(.home)
        XCTAssertTrue(app.wait(for: .runningBackground, timeout: 10))
        app.activate()
        expectBudget(60, in: app)
        XCTAssertFalse(app.navigationBars["Privacy"].exists)
        XCTAssertTrue(app.buttons["start"].isHittable)
        XCTAssertGreaterThan(app.staticTexts["status"].frame.minY, 0)
    }

    /// It can't be taken back on the same day, or raising the budget would be a way around it.
    @MainActor func testABudgetThatIsUsedUpEndsTheDay() {
        let app = openSettings(launch(scene: "ready"))
        for _ in 0..<6 { stepper(app, "Decrement").tap() }
        app.buttons["Done"].tap()
        expectBudget(15, in: app)
        XCTAssertTrue(app.staticTexts["status"].waitForLabel(containing: "That’s It for Today"))
        settle(app)
        capture("en-light-today-budget-lowered")
        openSettings(app)
        expectLocked(app, because: "again tomorrow")
        capture("en-light-settings-limit")
    }

    @MainActor func testNothingChangesDuringASessionAndItsBreak() {
        let session = openSettings(launch(scene: "session"))
        expectLocked(session, because: "a break stays a break")
        capture("en-light-settings-session")

        // Without `-appearance dark`, so the break has to turn the settings dark as well.
        let pause = openSettings(launch(scene: "pause", language: "de"))
        expectLocked(pause, because: "eine Pause bleibt")
        capture("de-light-settings-pause")
    }

    @MainActor func testTheSettingsOpenUpWhenTheBreakEnds() {
        let app = openSettings(launch(scene: "waking", appearance: "system"))
        expectLocked(app, because: "a break stays a break")
        XCTAssertTrue(app.staticTexts["settingsNote"].waitForLabel(containing: "in total each day", timeout: 90))
        XCTAssertTrue(app.buttons["Change Protected Apps"].isEnabled)
        settle(app)
        capture("en-light-settings-after-break")
        stepper(app, "Increment").tap()
        app.buttons["Done"].tap()
        expectBudget(50, in: app)
    }

    /// Without the permission, both ways to the apps say what is missing instead of doing nothing.
    @MainActor func testNoPermission() {
        let app = launch(scene: "setup")
        let alert = app.alerts["Screen Time Isn’t Available"]
        app.buttons["chooseApps"].tap()
        XCTAssertTrue(alert.waitForExistence(timeout: 5))
        alert.buttons.firstMatch.tap()
        XCTAssertTrue(alert.waitForNonExistence(timeout: 5))

        openSettings(app)
        capture("en-light-settings-setup")
        app.buttons["chooseAppsInSettings"].tap()
        XCTAssertTrue(alert.waitForExistence(timeout: 5))
        capture("en-light-settings-no-permission")
        alert.buttons.firstMatch.tap()
        XCTAssertTrue(app.navigationBars["Settings"].exists)
    }

    @MainActor func testInGermanAndDark() {
        let app = openSettings(launch(scene: "ready", language: "de", appearance: "dark"))
        capture("de-dark-settings")
        for (page, name) in [("So funktioniert’s", "how-it-works"), ("Datenschutz", "privacy")] {
            app.buttons[page].tap()
            XCTAssertTrue(app.navigationBars[page].waitForExistence(timeout: 5))
            settle(app)
            capture("de-dark-\(name)")
            app.navigationBars[page].buttons.firstMatch.tap()
            XCTAssertTrue(app.navigationBars["Einstellungen"].waitForExistence(timeout: 5))
        }
    }

    @MainActor func testWithLargestText() {
        let app = openSettings(launch(scene: "ready", language: "de", extra: largestText))
        capture("de-light-settings-largest-text")
        XCTAssertTrue(app.windows.firstMatch.frame.contains(app.steppers.firstMatch.frame))
        for (page, name) in [("So funktioniert’s", "how-it-works"), ("Datenschutz", "privacy")] {
            for _ in 0..<4 where !app.buttons[page].isHittable { app.swipeUp() }
            settle(app)
            if name == "privacy" { capture("de-light-settings-largest-text-end") }
            app.buttons[page].tap()
            XCTAssertTrue(app.navigationBars[page].waitForExistence(timeout: 5))
            settle(app)
            capture("de-light-\(name)-largest-text")
            app.navigationBars[page].buttons.firstMatch.tap()
            XCTAssertTrue(app.navigationBars["Einstellungen"].waitForExistence(timeout: 5))
        }
    }

    // MARK: Helpers

    @MainActor @discardableResult
    private func openSettings(_ app: XCUIApplication, line: UInt = #line) -> XCUIApplication {
        app.buttons["settings"].tap()
        XCTAssertTrue(app.staticTexts["settingsNote"].waitForExistence(timeout: 5), line: line)
        settle(app)
        return app
    }

    @MainActor private func stepper(_ app: XCUIApplication, _ button: String) -> XCUIElement {
        app.steppers.firstMatch.buttons[button]
    }

    /// Today's line about the budget, once the settings are gone.
    @MainActor private func expectBudget(_ minutes: Int, in app: XCUIApplication, line: UInt = #line) {
        XCTAssertTrue(app.staticTexts["settingsNote"].waitForNonExistence(timeout: 10), line: line)
        let budget = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH '15' AND label ENDSWITH 'used'")).firstMatch
        XCTAssertTrue(budget.waitForLabel(containing: "of \(minutes)"), "Shows: \(budget.label)", line: line)
    }

    /// The budget is only shown, the way to the apps is off, and the screen says why.
    @MainActor private func expectLocked(_ app: XCUIApplication, because reason: String, line: UInt = #line) {
        let note = app.staticTexts["settingsNote"]
        XCTAssertTrue(note.label.contains(reason), "Says: \(note.label)", line: line)
        XCTAssertTrue(app.any("settingsBudget").exists, line: line)
        XCTAssertFalse(app.steppers.firstMatch.exists, line: line)
        XCTAssertFalse(app.buttons["chooseAppsInSettings"].isEnabled, line: line)
    }
}
