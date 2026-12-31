import XCTest

/// The introduction on the first start. All other tests start after it.
final class OnboardingTests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    @MainActor func testTheWholeWay() throws {
        let app = launch(scene: "firstStart", extra: ["-picks", "example"])
        XCTAssertFalse(app.tabBars.firstMatch.exists)
        capture("en-light-onboarding-1-rule")
        try expectOurAccentColor()

        app.buttons["continue"].tap()
        expectTitle("What Do You Enjoy?", in: app)
        app.buttons["Music"].tap()
        XCTAssertTrue(app.buttons["Music"].isSelected)
        capture("en-light-onboarding-2-interests")

        app.buttons["continue"].tap()
        expectTitle("What Pulls You In?", in: app)
        capture("en-light-onboarding-3-apps")

        // The way back keeps what was chosen.
        app.navigationBars.buttons.firstMatch.tap()
        expectTitle("What Do You Enjoy?", in: app)
        XCTAssertTrue(app.buttons["Music"].isSelected)
        app.buttons["continue"].tap()
        expectTitle("What Pulls You In?", in: app)

        // Choosing apps leads straight to Today, where they can be opened.
        app.buttons["chooseApps"].tap()
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 10))
        settle(app)
        XCTAssertTrue(app.buttons["start"].isHittable)
        XCTAssertTrue(app.buttons["startSession"].exists)
        XCTAssertFalse(app.buttons["chooseApps"].exists)
        capture("en-light-onboarding-4-today")
    }

    @MainActor func testAuditingThePages() throws {
        // Shows everything the audits find in one run.
        continueAfterFailure = true
        let app = launch(scene: "firstStart")
        try audit(app, hasTextInBar: true)
        app.buttons["continue"].tap()
        expectTitle("What Do You Enjoy?", in: app)
        try audit(app, hasTextInBar: true)
        app.buttons["continue"].tap()
        expectTitle("What Pulls You In?", in: app)
        try audit(app, hasTextInBar: true)
    }

    /// Whoever says no to the permission stays on the page, and Today works without it.
    @MainActor func testWithoutThePermission() {
        let app = launch(scene: "firstStart", extra: ["-permission", "denied"])
        app.buttons["continue"].tap()
        expectTitle("What Do You Enjoy?", in: app)
        app.buttons["continue"].tap()
        expectTitle("What Pulls You In?", in: app)
        app.buttons["chooseApps"].tap()
        let alert = app.alerts["Screen Time Isn’t Available"]
        XCTAssertTrue(alert.waitForExistence(timeout: 5))
        settle(app)
        capture("en-light-onboarding-no-permission")
        alert.buttons.firstMatch.tap()
        XCTAssertTrue(alert.waitForNonExistence(timeout: 5))

        app.buttons["notNow"].tap()
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 10))
        settle(app)
        XCTAssertTrue(app.buttons["start"].isHittable)
        // It can be given later.
        scroll(downTo: app.buttons["chooseApps"], in: app)
        app.buttons["chooseApps"].tap()
        XCTAssertTrue(alert.waitForExistence(timeout: 5))
    }

    @MainActor func testClosingTheAppInTheMiddle() {
        let app = launch(scene: "firstStart")
        app.buttons["continue"].tap()
        expectTitle("What Do You Enjoy?", in: app)
        leave(app)
        app.activate()
        expectTitle("What Do You Enjoy?", in: app)
        app.terminate()

        let kept = ["-onboarding", "kept"]
        let again = launch(scene: "firstStart", extra: kept, title: "onboardingTitle")
        expectTitle("What Do You Enjoy?", in: again)
        // The pages before are still there.
        again.navigationBars.buttons.firstMatch.tap()
        XCTAssertTrue(again.staticTexts["status"].waitForExistence(timeout: 5))
        settle(again)
        again.buttons["skip"].tap()
        XCTAssertTrue(again.tabBars.firstMatch.waitForExistence(timeout: 10))
        again.terminate()

        // Once it's over, it never comes back.
        let later = launch(scene: "firstStart", extra: kept)
        XCTAssertTrue(later.tabBars.firstMatch.exists)
        XCTAssertFalse(later.buttons["skip"].exists)
    }

    @MainActor func testInGerman() {
        for appearance in ["light", "dark"] {
            capturePages("de-\(appearance)", launch(scene: "firstStart", language: "de", appearance: appearance))
        }
    }

    @MainActor func testOnASmallIPhone() {
        let small = ["-size", "small"]
        let normal = launch(scene: "firstStart", language: "de", extra: small)
        // The whole deal is in view, without scrolling.
        let budget = normal.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH 'Ein Budget'")).firstMatch
        XCTAssertTrue(budget.exists)
        XCTAssertLessThanOrEqual(budget.frame.maxY, normal.buttons["continue"].frame.minY)
        capturePages("de-light-small", normal)
        let app = launch(scene: "firstStart", language: "de", extra: small + largestText)
        capturePages("de-light-small-largest-text", app)
    }

    @MainActor func testWithLargestText() {
        capturePages("de-light-largest-text", launch(scene: "firstStart", language: "de", extra: largestText))
    }

    // MARK: Helpers

    /// Every page once, with its end if it scrolls. The buttons are in reach all the time.
    @MainActor private func capturePages(_ prefix: String, _ app: XCUIApplication) {
        for (page, button) in [("1-rule", "continue"), ("2-interests", "continue"), ("3-apps", "notNow")] {
            settle(app)
            XCTAssertTrue(app.buttons[button].isHittable, page)
            capture("\(prefix)-onboarding-\(page)")
            if prefix.contains("largest") || prefix.contains("small") {
                // The largest text makes a page about four screens long.
                for _ in 0..<(prefix.contains("largest") ? 5 : 2) { app.swipeUp() }
                settle(app)
                XCTAssertTrue(app.buttons[button].isHittable, page)
                capture("\(prefix)-onboarding-\(page)-end")
            }
            app.buttons[button].tap()
        }
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 10))
    }

    @MainActor private func expectTitle(_ title: String, in app: XCUIApplication, line: UInt = #line) {
        // During the transition, both pages are there.
        XCTAssertTrue(app.staticTexts[title].waitForExistence(timeout: 5) || app.any("onboardingTitle").label == title, line: line)
        settle(app)
    }
}
