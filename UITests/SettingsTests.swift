import AufblickCore
import XCTest

/// Opens the settings in every state. The budget has its place on the page of the blocking method. Budgets start at 45 minutes, and 15 of them are used already.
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
        openMethod(app)
        let methodNote = app.staticTexts["methodNote"]
        capture("en-light-method-choose-time")
        try audit(app, inSheet: "Blocking Method")
        for _ in 0..<5 { stepper(app, "Decrement").tap() }
        XCTAssertTrue(methodNote.label.contains("in total each day"))
        stepper(app, "Decrement").tap()
        XCTAssertTrue(methodNote.waitForLabel(containing: "already used 15"))
        settle(app)
        capture("en-light-settings-budget-ends-today")
        // It doesn't go below the smallest budget, or the steps back up wouldn't end at 60.
        stepper(app, "Decrement").tap()
        for _ in 0..<9 { stepper(app, "Increment").tap() }
        XCTAssertTrue(methodNote.waitForLabel(containing: "in total each day"))
        closeMethod(app)

        for (page, name) in [("How It Works", "how-it-works"), ("Help & Privacy", "help-and-privacy")] {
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
        openMethod(openSettings(app))
        stepper(app, "Increment").doubleTap()
        closeMethod(app)
        swipeDownSheet(titled: "Settings", in: app)
        expectBudget(55, in: app)

        openMethod(openSettings(app))
        stepper(app, "Increment").tap()
        closeMethod(app)
        app.buttons["Help & Privacy"].tap()
        XCTAssertTrue(app.navigationBars["Help & Privacy"].waitForExistence(timeout: 5))
        leave(app)
        app.activate()
        expectBudget(60, in: app)
        XCTAssertFalse(app.navigationBars["Help & Privacy"].exists)
        XCTAssertTrue(app.buttons["start"].isHittable)
        XCTAssertGreaterThan(app.staticTexts["status"].frame.minY, 0)
    }

    /// It can't be taken back on the same day, or raising the budget would be a way around it. So the only way there is
    /// a clear yes.
    @MainActor func testABudgetThatEndsTheDayNeedsAYes() {
        let app = openSettings(launch(scene: "ready"))
        lowerToWhatIsUsed(app)
        swipeDownSheet(titled: "Settings", in: app)
        settle(app)
        XCTAssertTrue(app.buttons["Done"].isHittable)

        let question = app.alerts["Keep Your Apps Closed Until Tomorrow?"]
        app.buttons["Done"].tap()
        XCTAssertTrue(question.waitForExistence(timeout: 5))
        settle(app)
        capture("en-light-settings-end-day")
        question.buttons["Cancel"].tap()
        XCTAssertTrue(question.waitForNonExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["settingsNote"].label.contains("already used 15"))

        app.buttons["Done"].tap()
        XCTAssertTrue(question.waitForExistence(timeout: 5))
        question.buttons["Keep Closed"].tap()
        expectBudget(15, in: app)
        XCTAssertTrue(app.staticTexts["status"].waitForLabel(containing: "That’s It for Today"))
        settle(app)
        capture("en-light-today-budget-lowered")
        openSettings(app)
        expectLocked(app, because: "again tomorrow")
        capture("en-light-settings-limit")
    }

    /// The iPhone may lock itself just when someone went too far. That's no yes, not even with the question on screen.
    @MainActor func testLeavingTheAppNeverEndsTheDay() {
        let app = launch(scene: "ready")
        for isAsked in [false, true] {
            openSettings(app)
            lowerToWhatIsUsed(app)
            if isAsked {
                app.buttons["Done"].tap()
                XCTAssertTrue(app.alerts.firstMatch.waitForExistence(timeout: 5))
            }
            leave(app)
            app.activate()
            expectBudget(45, in: app)
            XCTAssertFalse(app.alerts.firstMatch.exists)
            XCTAssertTrue(app.buttons["start"].isHittable)
        }
    }

    @MainActor func testMoreUsedThanTheBudgetAllows() {
        let app = launch(scene: "lowered")
        // Not the whole text, because `minutesText` puts a space before "min" that doesn't break.
        let used = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH '30' AND label ENDSWITH 'used today'")).firstMatch
        XCTAssertTrue(used.exists)
        scroll(downTo: used, in: app)
        capture("en-light-today-more-used-than-budget")
    }

    @MainActor func testNothingChangesDuringASessionAndItsBreak() {
        let session = openSettings(launch(scene: "session"))
        expectLocked(session, because: "a break stays a break")
        capture("en-light-settings-session")

        // Without `-appearance dark`, so the break has to turn the settings dark as well.
        let pause = openSettings(launch(scene: "pause", language: "de"))
        expectLocked(pause, because: "eine Pause bleibt")
        capture("de-light-settings-pause")
        openMethod(pause)
        capture("de-light-method-pause")
    }

    @MainActor func testTheSettingsOpenUpWhenTheBreakEnds() {
        let app = openSettings(launch(scene: "waking", appearance: "system"))
        XCTAssertTrue(app.staticTexts["settingsNote"].label.contains("a break stays a break"))
        XCTAssertFalse(app.buttons["chooseAppsInSettings"].isEnabled)
        // On the page of the method, because that one is open when the break ends.
        openMethod(app)
        XCTAssertTrue(app.staticTexts["methodNote"].waitForLabel(containing: "in total each day", timeout: 90))
        XCTAssertTrue(app.steppers.firstMatch.exists && app.buttons["reminders"].exists)
        settle(app)
        capture("en-light-method-after-break")
        closeMethod(app)
        XCTAssertTrue(app.buttons["Change Protected Apps"].isEnabled)
        openMethod(app)
        stepper(app, "Increment").tap()
        closeMethod(app)
        app.buttons["Done"].tap()
        expectBudget(50, in: app)
    }

    /// Without the permission, both ways to the apps say what is missing instead of doing nothing.
    @MainActor func testNoPermission() {
        let app = launch(scene: "setup")
        let alert = app.alerts["Screen Time Isn’t Available"]
        // Below the ideas, which work without protected apps.
        XCTAssertTrue(app.buttons["start"].exists)
        XCTAssertFalse(app.buttons["startSession"].exists)
        scroll(downTo: app.buttons["chooseApps"], in: app)
        capture("en-light-today-setup-end")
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

    /// Taking back the permission and giving it back is no way out of a break: whatever is chosen then only adds to the list.
    @MainActor func testGivingThePermissionBackDuringABreak() {
        let choice = ["-picks", "example"]
        let app = launch(scene: "withdrawn", appearance: "system", extra: choice)
        capture("en-light-today-withdrawn")
        app.buttons["chooseApps"].tap()
        XCTAssertTrue(app.staticTexts["status"].waitForLabel(containing: "Time for a Break"))
        settle(app)
        XCTAssertTrue(app.buttons["settings"].isHittable)
        openSettings(app)
        expectLocked(app, because: "a break stays a break")

        // The same from the settings, where the way back has to be open.
        let settings = openSettings(launch(scene: "withdrawn", appearance: "system", extra: choice))
        let note = settings.staticTexts["settingsNote"]
        XCTAssertTrue(note.label.contains("no access to Screen Time"), "Says: \(note.label)")
        XCTAssertTrue(note.label.contains("change your method and budget again at"), "Says: \(note.label)")
        XCTAssertFalse(note.label.contains("a break stays a break"))
        capture("en-light-settings-withdrawn")
        settings.buttons["chooseAppsInSettings"].tap()
        XCTAssertTrue(settings.buttons["Change Protected Apps"].waitForExistence(timeout: 5))
        settle(settings)
        XCTAssertTrue(settings.buttons["Done"].isHittable)
        expectLocked(settings, because: "a break stays a break")
    }

    /// Someone gives the permission back in the iOS Settings. The tokens from before may be void, so Aufblick doesn't claim
    /// that the apps are protected but asks for them again, even during the break.
    @MainActor func testTheAppsHaveToBeChosenAgain() throws {
        let returns = ["-permission", "returns", "-picks", "example"]
        let app = launch(scene: "withdrawn", appearance: "system", extra: returns)
        leave(app)
        app.activate()
        XCTAssertTrue(app.staticTexts["status"].waitForLabel(containing: "Time for a Break"))
        openSettings(app)
        let note = app.staticTexts["settingsNote"]
        XCTAssertTrue(note.label.contains("Choose your apps again"), "Says: \(note.label)")
        XCTAssertTrue(note.label.contains("change your method and budget again at"), "Says: \(note.label)")
        capture("en-light-settings-choose-again")
        app.buttons["Done"].tap()
        XCTAssertTrue(note.waitForNonExistence(timeout: 5))
        scroll(downTo: app.buttons["chooseApps"], in: app)
        capture("en-light-today-choose-again")
        try audit(app)
        app.buttons["chooseApps"].tap()
        XCTAssertTrue(app.buttons["chooseApps"].waitForNonExistence(timeout: 5))
        openSettings(app)
        expectLocked(app, because: "a break stays a break")

        // iOS may only say that it's missing, not that someone took it back.
        let unsaid = ["-permission", "returnsUnsaid"]
        let german = launch(scene: "withdrawn", language: "de", extra: unsaid + largestText)
        leave(german)
        german.activate()
        XCTAssertTrue(german.staticTexts["status"].waitForLabel(containing: "Pause"))
        scroll(downTo: german.buttons["chooseApps"], in: german)
        capture("de-dark-today-choose-again-largest-text")
    }

    @MainActor func testWithoutThePermissionInGerman() {
        for appearance in ["light", "dark"] {
            openSettings(launch(scene: "withdrawn", language: "de", appearance: appearance))
            capture("de-\(appearance)-settings-withdrawn")
        }
        openSettings(launch(scene: "withdrawn", language: "de", extra: largestText))
        capture("de-light-settings-withdrawn-largest-text")
    }

    /// iOS doesn't know the permission yet when Aufblick starts, and says so a moment later. Nobody was away meanwhile, so nothing
    /// is void, and Aufblick asks for nothing.
    @MainActor func testAPermissionThatIsKnownLate() {
        let app = launch(scene: "ready", extra: ["-permission", "late"])
        XCTAssertTrue(app.buttons["startSession"].waitForExistence(timeout: 15))
        XCTAssertFalse(app.buttons["chooseApps"].exists)
    }

    /// As if iOS had started the app before the first unlock, when the stored choice can't be read yet.
    @MainActor func testTheChoiceOfAppsIsReadAgain() {
        let app = launch(scene: "ready", extra: ["-apps", "late"])
        XCTAssertTrue(app.buttons["chooseApps"].exists)
        XCTAssertFalse(app.buttons["startSession"].exists)
        leave(app)
        app.activate()
        XCTAssertTrue(app.buttons["startSession"].waitForExistence(timeout: 10))
        XCTAssertFalse(app.buttons["chooseApps"].exists)
    }

    @MainActor func testTheQuestionInGermanAndWithLargestText() {
        let app = openSettings(launch(scene: "ready", language: "de"))
        lowerToWhatIsUsed(app)
        let question = app.alerts["Apps bis morgen geschlossen lassen?"]
        app.buttons["Fertig"].tap()
        XCTAssertTrue(question.waitForExistence(timeout: 5))
        settle(app)
        capture("de-light-settings-end-day")

        let large = openSettings(launch(scene: "ready", language: "de", extra: largestText))
        lowerToWhatIsUsed(large)
        // What happens stands at the end of the note. On the page of the method it's the same one.
        let note = large.staticTexts["settingsNote"], screen = large.windows.firstMatch.frame
        for _ in 0..<4 where note.frame.maxY > screen.maxY { large.swipeUp() }
        settle(large)
        capture("de-light-settings-budget-ends-today-largest-text")
        XCTAssertLessThanOrEqual(note.frame.maxY, screen.maxY)
        large.buttons["Fertig"].tap()
        XCTAssertTrue(question.waitForExistence(timeout: 5))
        settle(large)
        capture("de-light-settings-end-day-largest-text")
        XCTAssertTrue(question.buttons["Abbrechen"].isHittable)
        XCTAssertTrue(question.buttons["Geschlossen lassen"].isHittable)
    }

    @MainActor func testInGermanAndDark() {
        let app = openSettings(launch(scene: "ready", language: "de", appearance: "dark"))
        capture("de-dark-settings")
        openMethod(app)
        capture("de-dark-method-choose-time")
        closeMethod(app)
        for (page, name) in [("So funktioniert’s", "how-it-works"), ("Hilfe und Datenschutz", "help-and-privacy")] {
            app.buttons[page].tap()
            XCTAssertTrue(app.navigationBars[page].waitForExistence(timeout: 5))
            settle(app)
            capture("de-dark-\(name)")
            app.navigationBars[page].buttons.firstMatch.tap()
            XCTAssertTrue(app.navigationBars["Einstellungen"].waitForExistence(timeout: 5))
        }
    }

    /// Both pages, in the language of the app. Only the last step really leaves it: whether the page is there is not our test.
    @MainActor func testTheWebPages() {
        for (language, page) in [(WebPage.Language.english, "Help & Privacy"), (.german, "Hilfe und Datenschutz")] {
            let app = openSettings(launch(scene: "ready", language: language.rawValue))
            app.buttons[page].tap()
            XCTAssertTrue(app.navigationBars[page].waitForExistence(timeout: 5))
            let support = webLink(to: .support, in: language, of: app)
            XCTAssertTrue(support.isHittable)
            // A version and a build number, with nothing missing.
            XCTAssertNotNil(
                support.label.range(of: #"Version \d+\.\d+\.\d+ \(\d+\)$"#, options: .regularExpression), support.label)
            let policy = webLink(to: .privacyPolicy, in: language, of: app)
            XCTAssertTrue(policy.isHittable)
            guard language == .german else { continue }
            policy.tap()
            let browser = XCUIApplication(bundleIdentifier: "com.apple.mobilesafari")
            XCTAssertTrue(browser.wait(for: .runningForeground, timeout: 60))
            // Or the way back to Safari stands next to the clock in all later tests.
            browser.terminate()
            XCUIDevice.shared.press(.home)
        }
    }

    @MainActor private func webLink(to page: WebPage, in language: WebPage.Language, of app: XCUIApplication) -> XCUIElement {
        app.any(page.url(in: language)?.absoluteString ?? "")
    }

    @MainActor func testWithLargestText() {
        let app = openSettings(launch(scene: "ready", language: "de", extra: largestText))
        capture("de-light-settings-largest-text")
        openMethod(app)
        capture("de-light-method-largest-text")
        scroll(downTo: app.steppers.firstMatch, in: app)
        capture("de-light-method-largest-text-end")
        XCTAssertTrue(app.windows.firstMatch.frame.contains(app.steppers.firstMatch.frame))
        closeMethod(app)
        for (page, name) in [("So funktioniert’s", "how-it-works"), ("Hilfe und Datenschutz", "help-and-privacy")] {
            scroll(downTo: app.buttons[page], in: app)
            if name == "help-and-privacy" { capture("de-light-settings-largest-text-end") }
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

    @MainActor @discardableResult
    private func openMethod(_ app: XCUIApplication, line: UInt = #line) -> XCUIApplication {
        app.buttons["method"].tap()
        XCTAssertTrue(app.any("chooseTime").waitForExistence(timeout: 5), line: line)
        settle(app)
        return app
    }

    /// Back to the settings.
    @MainActor private func closeMethod(_ app: XCUIApplication, line: UInt = #line) {
        let bar = app.navigationBars.matching(NSPredicate(format: "identifier IN {'Blocking Method', 'Blockiermethode'}")).firstMatch
        bar.buttons.firstMatch.tap()
        XCTAssertTrue(app.staticTexts["settingsNote"].waitForExistence(timeout: 5), line: line)
        settle(app)
    }

    /// From 45 down to the 15 minutes that are used already.
    @MainActor private func lowerToWhatIsUsed(_ app: XCUIApplication) {
        openMethod(app)
        if !app.steppers.firstMatch.isHittable { scroll(downTo: app.steppers.firstMatch, in: app) }
        // Not by its name, which depends on the language.
        for _ in 0..<6 { app.steppers.firstMatch.buttons.element(boundBy: 0).tap() }
        closeMethod(app)
    }

    /// Today's line about the budget, once the settings are gone.
    @MainActor private func expectBudget(_ minutes: Int, in app: XCUIApplication, line: UInt = #line) {
        XCTAssertTrue(app.staticTexts["settingsNote"].waitForNonExistence(timeout: 10), line: line)
        let budget = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH '15' AND label ENDSWITH 'used'")).firstMatch
        XCTAssertTrue(budget.waitForLabel(containing: "of \(minutes)"), "Shows: \(budget.label)", line: line)
    }

    /// Method and budget are only shown, the way to the apps is off, and the screen says why.
    @MainActor private func expectLocked(_ app: XCUIApplication, because reason: String, line: UInt = #line) {
        let note = app.staticTexts["settingsNote"]
        XCTAssertTrue(note.label.contains(reason), "Says: \(note.label)", line: line)
        XCTAssertFalse(app.buttons["chooseAppsInSettings"].isEnabled, line: line)
        openMethod(app, line: line)
        XCTAssertTrue(app.staticTexts["methodNote"].label.contains(reason), "Says: \(app.staticTexts["methodNote"].label)", line: line)
        XCTAssertTrue(app.any("methodMinutes").exists, line: line)
        XCTAssertFalse(app.steppers.firstMatch.exists, line: line)
        XCTAssertTrue(app.any("reminders").exists, line: line)
        XCTAssertFalse(app.buttons["reminders"].exists, line: line)
        closeMethod(app, line: line)
    }
}
