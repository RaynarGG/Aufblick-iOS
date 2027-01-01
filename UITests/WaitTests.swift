import XCTest

/// The way into the apps: a moment to think, and what the screen promises before someone decides.
/// Budgets start at 45 minutes, and 15 of them are used already.
final class WaitTests: XCTestCase {
    /// When the last tap on the way in began, so the wait is never shorter than the time since then.
    private var setOut = Date.distantFuture

    override func setUp() {
        continueAfterFailure = false
    }

    /// With the wait as long as it really is. How much of it the first picture shows depends on the Mac.
    @MainActor func testStartingASession() {
        let app = launch(scene: "ready", wait: nil)
        let start = tapWay("startSession", in: app, toFind: "confirmSession")
        // On a slow Mac the wait may be over by now. The button is read before the clock, so it can't fail for that.
        let works = start.isEnabled
        XCTAssertTrue(!works || Date.now.timeIntervalSince(setOut) >= 5)
        capture("en-light-session-picker-wait")
        XCTAssertTrue(start.waitUntilEnabled(timeout: 30))
        XCTAssertGreaterThanOrEqual(Date.now.timeIntervalSince(setOut), 5)
        settle(app)
        capture("en-light-session-picker")
        // The end of the break moves on while someone still thinks, and nothing else is drawn again by then.
        let note = app.staticTexts["breakNote"], first = note.label
        XCTAssertTrue(first.contains("break, until"))
        XCTAssertTrue(note.waitForLabel(otherThan: first, timeout: 90))
        XCTAssertTrue(note.label.contains("break, until"))
        start.tap()
        XCTAssertTrue(app.staticTexts["status"].waitForLabel(containing: "Your Session Is Running"))
        XCTAssertTrue(app.staticTexts["When the time is up, your apps take a break of the same length."].exists)
    }

    @MainActor func testUsingTheEmergencyPass() {
        let app = launch(scene: "pause", language: "de", appearance: "dark", wait: nil)
        let start = tapWay("Notfallpass nutzen", in: app, toFind: "confirmPass")
        settle(app)
        capture("de-dark-pass-question-wait")
        XCTAssertTrue(start.waitUntilEnabled(timeout: 60))
        XCTAssertGreaterThanOrEqual(Date.now.timeIntervalSince(setOut), 15)
        settle(app)
        capture("de-dark-pass-question")
        start.tap()
        XCTAssertTrue(app.staticTexts["status"].waitForLabel(containing: "Notfallpass läuft"))
        settle(app)
        capture("de-dark-today-pass")
    }

    /// Turning back never takes a moment. Setting out again does, and so does another length. That one uses up the
    /// budget, so no screen may promise a break any more.
    @MainActor func testNobodyGetsAroundTheWait() {
        let app = launch(scene: "ready", wait: 20)
        var start = tapWay("startSession", in: app, toFind: "confirmSession")
        XCTAssertFalse(start.isEnabled)
        // VoiceOver hears what it waits for, because it can't see that the button is gray.
        XCTAssertTrue(start.label.hasPrefix("Start "), start.label)
        XCTAssertEqual(start.value as? String, "Take a breath. Ready in a moment.")
        app.buttons["Not Now"].tap()
        XCTAssertTrue(start.waitForNonExistence(timeout: 5))
        settle(app)

        start = tapWay("startSession", in: app, toFind: "confirmSession")
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH '30'")).firstMatch.tap()
        XCTAssertTrue(app.staticTexts["breakNote"].waitForLabel(containing: "stay closed until tomorrow"))
        XCTAssertFalse(start.isEnabled)
        start.tap()
        XCTAssertTrue(start.exists)
        capture("en-light-session-picker-ends-day")
        XCTAssertTrue(start.waitUntilEnabled(timeout: 60))
        XCTAssertGreaterThanOrEqual(Date.now.timeIntervalSince(setOut), 20)
        XCTAssertNotEqual(start.value as? String, "Take a breath. Ready in a moment.")
        start.tap()
        XCTAssertTrue(app.staticTexts["status"].waitForLabel(containing: "Your Session Is Running"))
        XCTAssertTrue(app.staticTexts["After this session, your apps stay closed until tomorrow."].exists)
        app.swipeUp()
        settle(app)
        capture("en-light-today-last-session")
    }

    /// Whoever still thinks about the pass when the break ends doesn't need it any more.
    @MainActor func testTheQuestionEndsWithTheBreak() {
        let app = launch(scene: "waking", appearance: "system")
        let confirm = tapWay("Use Emergency Pass", in: app, toFind: "confirmPass")
        XCTAssertTrue(confirm.waitForNonExistence(timeout: 90))
        XCTAssertTrue(app.staticTexts["status"].waitForLabel(containing: "Look Up for a Moment"))
        settle(app)
        XCTAssertFalse(app.alerts.firstMatch.exists)
        XCTAssertTrue(app.buttons["startSession"].exists)
    }

    /// Screen Time doesn't always open the apps. Then the question says so and stays, because the wait is over already.
    /// Whoever leaves instead starts anew, without an old message.
    @MainActor func testWhenScreenTimeRefuses() {
        let app = launch(scene: "ready", language: "de", wait: 3, extra: ["-refuse", "2"])
        let alert = app.alerts["Apps lassen sich nicht öffnen"]
        var start = tapWay("startSession", in: app, toFind: "confirmSession")
        XCTAssertTrue(start.waitUntilEnabled(timeout: 30))
        start.tap()
        XCTAssertTrue(alert.waitForExistence(timeout: 5))
        leave(app)
        app.activate()
        XCTAssertTrue(app.staticTexts["status"].waitForExistence(timeout: 10))
        XCTAssertTrue(start.waitForNonExistence(timeout: 5))
        settle(app)
        XCTAssertFalse(alert.exists)

        start = tapWay("startSession", in: app, toFind: "confirmSession")
        XCTAssertFalse(alert.exists)
        XCTAssertTrue(start.waitUntilEnabled(timeout: 30))
        start.tap()
        XCTAssertTrue(alert.waitForExistence(timeout: 5))
        settle(app)
        capture("de-light-session-picker-refused")
        alert.buttons.firstMatch.tap()
        XCTAssertTrue(alert.waitForNonExistence(timeout: 5))
        XCTAssertTrue(start.isEnabled)
        start.tap()
        XCTAssertTrue(app.staticTexts["status"].waitForLabel(containing: "Deine Sitzung läuft"))
    }

    /// The longest texts at the largest size: what follows, the button that says why it waits, and the way back.
    @MainActor func testTheWaitWithLargestText() {
        let picker = launch(scene: "lastMinutes", language: "de", wait: 9, extra: largestText)
        let start = tapWay("startSession", in: picker, toFind: "confirmSession")
        capture("de-light-session-picker-wait-largest-text")
        let screen = picker.windows.firstMatch.frame, note = picker.staticTexts["breakNote"]
        XCTAssertTrue(note.label.contains("bis morgen geschlossen"))
        XCTAssertLessThanOrEqual(note.frame.maxY, start.frame.minY)
        XCTAssertTrue(screen.contains(start.frame))
        let choices = picker.buttons.matching(NSPredicate(format: "label BEGINSWITH '2' AND label ENDSWITH 'Min.'"))
        XCTAssertLessThanOrEqual(choices.firstMatch.frame.maxY, note.frame.minY)
        // Nothing moves when the wait is over.
        let before = start.frame
        XCTAssertTrue(start.waitUntilEnabled(timeout: 30))
        settle(picker)
        XCTAssertEqual(start.frame, before)

        let pass = launch(scene: "limit", language: "de", wait: 9, extra: largestText)
        let confirm = tapWay("Notfallpass nutzen", in: pass, toFind: "confirmPass")
        capture("de-dark-pass-question-wait-largest-text")
        XCTAssertTrue(screen.contains(confirm.frame))
        let message = pass.staticTexts["passMessage"]
        XCTAssertTrue(message.label.contains("3\u{00A0}Min."))
        XCTAssertLessThanOrEqual(message.frame.maxY, confirm.frame.minY)
        XCTAssertTrue(pass.buttons["Doch nicht"].isHittable)
        XCTAssertTrue(confirm.waitUntilEnabled(timeout: 30))
        settle(pass)
        capture("de-dark-pass-question-largest-text")
    }

    /// The offers for afterwards appear from top to bottom, each after a quarter of the wait. Their room is there from the start, so
    /// nothing moves, but a tap into it chooses nothing.
    @MainActor func testTheOffersAppearOneAfterTheOther() {
        let app = launch(scene: "ready", toDos: "many", language: "de", wait: 80)
        let start = tapWay("startSession", in: app, toFind: "confirmSession")
        let offers = app.buttons.matching(identifier: "afterwards"), later = app.buttons["decideLater"]
        settle(app)
        let places = [later.frame, start.frame, app.navigationBars["Wie lange?"].frame]
        XCTAssertEqual(offers.count, 0)
        XCTAssertTrue(later.isSelected)
        later.coordinate(withNormalizedOffset: CGVector(dx: 0.3, dy: 0.5)).withOffset(CGVector(dx: 0, dy: -60)).tap()
        XCTAssertTrue(later.isSelected)
        capture("de-light-session-picker-wait-no-offer-yet")

        // Choosing a length is thinking, too, so they don't begin again.
        XCTAssertTrue(offers.firstMatch.waitForExistence(timeout: 40))
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH '15'")).firstMatch.tap()
        settle(app)
        XCTAssertTrue((1...2).contains(offers.count))
        XCTAssertFalse(start.isEnabled)
        capture("de-light-session-picker-wait-first-offer")
        offers.firstMatch.tap()
        XCTAssertTrue(offers.firstMatch.isSelected)

        XCTAssertTrue(offers.element(boundBy: 2).waitForExistence(timeout: 60))
        XCTAssertEqual(offers.count, 3)
        XCTAssertFalse(start.isEnabled)
        XCTAssertTrue(start.waitUntilEnabled(timeout: 60))
        settle(app)
        XCTAssertEqual([later.frame, start.frame, app.navigationBars["Wie lange?"].frame], places)
        XCTAssertTrue(offers.firstMatch.isSelected)
        capture("de-light-session-picker-after-the-wait")
    }

    /// The largest size below the accessibility sizes, in the dark.
    @MainActor func testTheWaitWithLargeText() {
        let app = launch(
            scene: "ready", language: "de", appearance: "dark", wait: 24,
            extra: ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryXXXL"])
        let start = tapWay("startSession", in: app, toFind: "confirmSession")
        XCTAssertTrue(app.buttons["afterwards"].firstMatch.waitForExistence(timeout: 20))
        settle(app)
        capture("de-dark-session-picker-wait-large-text")
        let before = start.frame
        XCTAssertTrue(start.waitUntilEnabled(timeout: 60))
        settle(app)
        XCTAssertEqual(start.frame, before)
        capture("de-dark-session-picker-large-text")
    }

    @MainActor func testAuditingTheWait() throws {
        // Shows everything the audits find in one run.
        continueAfterFailure = true
        let picker = launch(scene: "ready", wait: 900)
        tapWay("startSession", in: picker, toFind: "confirmSession")
        settle(picker)
        try audit(picker, inSheet: "How Long?")

        let pass = launch(scene: "limit", wait: 900)
        tapWay("Use Emergency Pass", in: pass, toFind: "confirmPass")
        settle(pass)
        capture("en-light-pass-question-wait")
        try audit(pass, inSheet: "Use Today’s Emergency Pass?")
    }

    /// Taps the way in, and returns the button that opens the apps.
    @MainActor @discardableResult
    private func tapWay(
        _ way: String, in app: XCUIApplication, toFind confirm: String, line: UInt = #line
    ) -> XCUIElement {
        scroll(downTo: app.buttons[way], in: app)
        setOut = .now
        app.buttons[way].tap()
        let button = app.buttons[confirm]
        XCTAssertTrue(button.waitForExistence(timeout: 5), line: line)
        return button
    }
}
