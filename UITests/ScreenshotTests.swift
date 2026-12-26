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

    /// What someone sees who comes from the shield and scrolls down.
    @MainActor func testEndOfTodayScreen() {
        for (scene, appearance) in [("ready", "light"), ("pause", "dark")] {
            launch(scene: scene, language: "de", appearance: appearance).swipeUp()
            capture("de-\(appearance)-today-\(scene)-end")
        }
    }

    @MainActor func testDoingAnIdea() throws {
        let app = launch(scene: "ready")
        app.buttons["Low"].tap()
        app.buttons["otherIdeas"].tap()
        app.buttons["startIdea"].tap()
        let finish = app.buttons["finishIdea"]
        XCTAssertTrue(finish.waitForExistence(timeout: 5))
        capture("en-light-today-doing")
        try audit(app)
        finish.tap()
        XCTAssertTrue(app.staticTexts["status"].waitForLabel(containing: "Well Done!"))
        XCTAssertTrue(app.staticTexts["Done today: 1"].exists)
        capture("en-light-today-finished")
    }

    @MainActor func testLargestText() {
        let app = launch(scene: "ready", language: "de", extra: [
            "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL",
        ])
        capture("de-light-today-largest-text")
        app.swipeUp()
        capture("de-light-today-largest-text-ideas")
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
    }

    /// Contrast is computed from the palette instead: the audit misjudges text on gradients.
    @MainActor private func audit(_ app: XCUIApplication) throws {
        try app.performAccessibilityAudit(for: [.dynamicType, .hitRegion, .sufficientElementDescription, .textClipped])
    }

    @MainActor @discardableResult
    private func launch(scene: String, language: String = "en", appearance: String = "light", extra: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = [
            "-scene", scene,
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

private extension XCUIElement {
    @MainActor func waitForLabel(containing text: String, timeout: TimeInterval = 5) -> Bool {
        let predicate = NSPredicate(format: "label CONTAINS %@", text)
        return XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: predicate, object: self)], timeout: timeout) == .completed
    }
}
