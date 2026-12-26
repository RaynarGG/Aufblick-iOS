import XCTest

/// Walks through every state of the app. CI exports the screenshots, so agents and people can see
/// the result without a Mac.
final class ScreenshotTests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    @MainActor func testEnglishLight() {
        XCUIDevice.shared.appearance = .light
        for scene in ["setup", "ready", "session", "pause", "limit"] {
            launch(scene: scene)
            capture("en-light-focus-\(scene)")
        }
    }

    @MainActor func testGermanDark() {
        XCUIDevice.shared.appearance = .dark
        for scene in ["setup", "ready", "session", "pause", "limit"] {
            launch(scene: scene, language: "de")
            capture("de-dark-focus-\(scene)")
        }
    }

    @MainActor func testLargestText() {
        XCUIDevice.shared.appearance = .light
        launch(scene: "ready", language: "de", extra: [
            "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL",
        ])
        capture("de-light-focus-ready-largest-text")
    }

    @MainActor func testStartingASession() {
        XCUIDevice.shared.appearance = .light
        let app = launch(scene: "ready")
        app.buttons["startSession"].tap()
        let start = app.buttons["Start 5 min"]
        XCTAssertTrue(start.waitForExistence(timeout: 5))
        capture("en-light-session-picker")
        start.tap()
        let status = app.staticTexts["status"]
        XCTAssertTrue(status.waitForExistence(timeout: 5))
        XCTAssertTrue(status.waitForLabel(containing: "Your Session Is Running"))
    }

    @MainActor func testAccessibilityAudit() throws {
        for scene in ["setup", "ready", "pause"] {
            let app = launch(scene: scene)
            // Contrast is computed from the palette instead: the audit misjudges text on gradients.
            try app.performAccessibilityAudit(for: [.dynamicType, .hitRegion, .sufficientElementDescription, .textClipped])
        }
    }

    @MainActor @discardableResult
    private func launch(scene: String, language: String = "en", extra: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = [
            "-scene", scene,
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
