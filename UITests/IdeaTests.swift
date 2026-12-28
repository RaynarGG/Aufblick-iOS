import XCTest

/// Interests, "Not for Me", and the way back. For the app it's about 2 PM, so everything here fits the time of day.
final class IdeaTests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    @MainActor func testNotForMe() throws {
        let app = launch(scene: "ready")
        let first = openIdea(in: app).label
        app.buttons["moreAboutIdea"].tap()
        let notForMe = item("Not for Me", in: app)
        XCTAssertTrue(notForMe.waitForExistence(timeout: 5))
        settle(app)
        capture("en-light-today-not-for-me")
        notForMe.tap()

        // Right where it was, without scrolling, and there's still exactly one thing to do.
        let undo = app.buttons["undoHide"]
        XCTAssertTrue(undo.waitForExistence(timeout: 5))
        settle(app)
        XCTAssertTrue(undo.isHittable)
        XCTAssertFalse(app.buttons[first].exists)
        XCTAssertEqual(app.buttons.matching(identifier: "start").count, 1)
        capture("en-light-today-idea-hidden")
        try auditCompletely(app)

        // Two in a row come back one after the other.
        let second = openIdea(in: app).label
        hideOpenIdea("Not for Me", in: app)
        XCTAssertTrue(app.buttons[second].waitForNonExistence(timeout: 5))
        undo.tap()
        XCTAssertTrue(app.buttons[second].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons[first].exists)
        undo.tap()
        XCTAssertTrue(undo.waitForNonExistence(timeout: 5))
        XCTAssertEqual(openIdea(in: app).label, first)
    }

    /// A to-do is on top here, so hiding an idea gives the main button back to it.
    @MainActor func testNotForMeBelowToDos() {
        let app = launch(scene: "ready", toDos: "few", extra: ["-interests", "technology"])
        let idea = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Watch a Tech Tutorial'")).firstMatch
        XCTAssertFalse(app.buttons["moreAboutIdea"].exists)
        for _ in 0..<4 where !idea.isHittable { app.swipeUp() }
        idea.tap()
        XCTAssertTrue(idea.isSelected)
        hideOpenIdea("Not for Me", in: app)
        XCTAssertTrue(idea.waitForNonExistence(timeout: 5))
        XCTAssertTrue(app.buttons["Call the dentist"].isSelected)
        XCTAssertEqual(app.buttons.matching(identifier: "start").count, 1)
        capture("en-light-today-idea-hidden-below-todos")
        app.buttons["undoHide"].tap()
        XCTAssertTrue(idea.waitForExistence(timeout: 5))
        XCTAssertTrue(idea.isSelected)

        // Whoever comes back later starts fresh, and the idea stays hidden.
        hideOpenIdea("Not for Me", in: app)
        XCTAssertTrue(idea.waitForNonExistence(timeout: 5))
        XCUIDevice.shared.press(.home)
        XCTAssertTrue(app.wait(for: .runningBackground, timeout: 10))
        app.activate()
        XCTAssertTrue(app.buttons["undoHide"].waitForNonExistence(timeout: 10))
        openPage("Hidden Ideas", in: app)
        XCTAssertTrue(app.buttons["Show Again: Watch a Tech Tutorial"].exists)
    }

    @MainActor func testShowingAnIdeaAgain() throws {
        let app = launch(scene: "ready")
        let first = openIdea(in: app).label
        app.buttons["settings"].tap()
        XCTAssertTrue(app.buttons["Interests"].waitForExistence(timeout: 5))
        // Nobody needs an empty page.
        XCTAssertFalse(app.buttons["Hidden Ideas"].exists)
        app.buttons["Done"].tap()
        XCTAssertTrue(app.buttons["Done"].waitForNonExistence(timeout: 5))

        hideOpenIdea("Not for Me", in: app)
        XCTAssertTrue(app.buttons["undoHide"].waitForExistence(timeout: 5))
        openPage("Hidden Ideas", in: app)
        let showAgain = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Show Again'")).firstMatch
        XCTAssertTrue(first.hasPrefix(showAgain.label.replacingOccurrences(of: "Show Again: ", with: "")))
        capture("en-light-settings-hidden-ideas")
        try auditCompletely(app, inSheet: "Hidden Ideas")
        showAgain.tap()
        XCTAssertTrue(app.staticTexts["You haven’t hidden any ideas."].waitForExistence(timeout: 5))
        XCTAssertFalse(showAgain.exists)
        app.navigationBars["Hidden Ideas"].buttons.firstMatch.tap()
        XCTAssertTrue(app.buttons["Interests"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["Hidden Ideas"].exists)
        app.buttons["Done"].tap()
        XCTAssertTrue(app.buttons["Done"].waitForNonExistence(timeout: 5))
        XCTAssertEqual(openIdea(in: app).label, first)
        XCTAssertFalse(app.buttons["undoHide"].exists)
    }

    @MainActor func testInterests() throws {
        let app = launch(scene: "ready")
        openPage("Interests", in: app)
        try auditCompletely(app, inSheet: "Interests")
        for interest in ["Household", "Music", "Household"] { app.buttons[interest].tap() }
        XCTAssertTrue(app.buttons["Music"].isSelected)
        XCTAssertFalse(app.buttons["Household"].isSelected)
        settle(app)
        capture("en-light-settings-interests")
        closeSettings(from: "Interests", done: "Done", in: app)
        let titles = ["Practice Music for 15 Minutes", "Discover a New Artist or Genre"]
        let idea = openIdea(in: app).label
        XCTAssertTrue(titles.contains { idea.hasPrefix($0) }, idea)
        for title in titles {
            XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", title)).firstMatch.exists, title)
        }
        settle(app)
        capture("en-light-today-with-interest")
    }

    /// Nobody is left with an empty screen that says nothing.
    @MainActor func testEverythingHidden() throws {
        let app = launch(scene: "ready", language: "de", extra: ["-hidden", "all"])
        XCTAssertTrue(app.staticTexts["Gerade passen nur ausgeblendete Ideen."].exists)
        XCTAssertTrue(app.any("addToDo").exists)
        settle(app)
        capture("de-light-today-everything-hidden")
        try auditCompletely(app)
        let hiddenIdeas = app.buttons["Ausgeblendete Ideen"]
        for _ in 0..<4 where !hiddenIdeas.isHittable { app.swipeUp() }
        hiddenIdeas.tap()
        XCTAssertTrue(app.navigationBars["Ausgeblendete Ideen"].waitForExistence(timeout: 5))
        settle(app)
        capture("de-light-settings-hidden-ideas-all")
        app.buttons["Wieder zeigen: Eine Schublade oder ein Regal ordnen"].tap()
        XCTAssertTrue(app.buttons["Wieder zeigen: Eine Schublade oder ein Regal ordnen"].waitForNonExistence(timeout: 5))
        swipeDownSheet(titled: "Ausgeblendete Ideen", in: app)
        XCTAssertTrue(app.navigationBars["Ausgeblendete Ideen"].waitForNonExistence(timeout: 5))
        XCTAssertTrue(openIdea(in: app).label.hasPrefix("Eine Schublade oder ein Regal ordnen"))
        XCTAssertTrue(app.buttons["start"].exists)
    }

    @MainActor func testIdeasInGermanAndDark() {
        let app = launch(
            scene: "ready", language: "de", appearance: "dark",
            extra: ["-interests", "music,cooking,nature", "-hidden", "laundry,pushUps"])
        app.buttons["moreAboutIdea"].tap()
        XCTAssertTrue(item("Nicht für mich", in: app).waitForExistence(timeout: 5))
        settle(app)
        capture("de-dark-today-not-for-me")
        item("Nicht für mich", in: app).tap()
        XCTAssertTrue(app.buttons["undoHide"].waitForExistence(timeout: 5))
        settle(app)
        capture("de-dark-today-idea-hidden")
        for (page, name) in [("Interessen", "interests"), ("Ausgeblendete Ideen", "hidden-ideas")] {
            openPage(page, in: app)
            capture("de-dark-settings-\(name)")
            closeSettings(from: page, done: "Fertig", in: app)
        }
    }

    @MainActor func testIdeasWithLargestText() {
        let app = launch(
            scene: "ready", language: "de",
            extra: largestText + ["-interests", "social,technology", "-hidden", "cookAbroad,planTomorrow"])
        let more = app.buttons["moreAboutIdea"], start = app.buttons["start"]
        let screen = app.windows.firstMatch.frame
        for _ in 0..<8 where !more.isHittable || more.frame.maxY > screen.height * 0.85 { app.swipeUp(velocity: .slow) }
        settle(app)
        capture("de-light-today-largest-text-more")
        XCTAssertGreaterThanOrEqual(more.frame.minY, start.frame.maxY)
        more.tap()
        XCTAssertTrue(item("Nicht für mich", in: app).waitForExistence(timeout: 5))
        settle(app)
        capture("de-light-today-largest-text-not-for-me")
        item("Nicht für mich", in: app).tap()
        XCTAssertTrue(app.buttons["undoHide"].waitForExistence(timeout: 5))
        for _ in 0..<4 where !app.buttons["undoHide"].isHittable { app.swipeDown(velocity: .slow) }
        settle(app)
        capture("de-light-today-largest-text-idea-hidden")
        for (page, name) in [("Interessen", "interests"), ("Ausgeblendete Ideen", "hidden-ideas")] {
            openPage(page, in: app)
            capture("de-light-settings-\(name)-largest-text")
            closeSettings(from: page, done: "Fertig", in: app)
        }
    }

    @MainActor func testEverythingHiddenWithLargestText() {
        let app = launch(scene: "ready", language: "de", extra: largestText + ["-hidden", "all"])
        let hiddenIdeas = app.buttons["Ausgeblendete Ideen"]
        let screen = app.windows.firstMatch.frame
        for _ in 0..<8 where !hiddenIdeas.isHittable || hiddenIdeas.frame.maxY > screen.height * 0.85 {
            app.swipeUp(velocity: .slow)
        }
        settle(app)
        capture("de-light-today-everything-hidden-largest-text")
        XCTAssertTrue(hiddenIdeas.isHittable)
    }

    // MARK: Helpers

    /// The idea that shows its reason and carries the main button.
    @MainActor private func openIdea(in app: XCUIApplication) -> XCUIElement {
        app.scrollViews.buttons.matching(NSPredicate(format: "isSelected == true")).firstMatch
    }

    /// A line in an open menu. iOS reads its second line together with the first.
    @MainActor private func item(_ title: String, in app: XCUIApplication) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", title)).firstMatch
    }

    @MainActor private func hideOpenIdea(_ title: String, in app: XCUIApplication, line: UInt = #line) {
        let more = app.buttons["moreAboutIdea"]
        for _ in 0..<4 where !more.isHittable { app.swipeUp() }
        more.tap()
        XCTAssertTrue(item(title, in: app).waitForExistence(timeout: 5), line: line)
        settle(app)
        item(title, in: app).tap()
        XCTAssertTrue(item(title, in: app).waitForNonExistence(timeout: 5), line: line)
    }

    /// Opens the settings and one of their pages.
    @MainActor private func openPage(_ page: String, in app: XCUIApplication, line: UInt = #line) {
        app.buttons["settings"].tap()
        XCTAssertTrue(app.staticTexts["settingsNote"].waitForExistence(timeout: 5), line: line)
        settle(app)
        // With large text, rows further down don't exist before they come into view.
        let row = app.buttons[page]
        for _ in 0..<6 where !row.exists || !row.isHittable { app.swipeUp() }
        row.tap()
        XCTAssertTrue(app.navigationBars[page].waitForExistence(timeout: 5), line: line)
        settle(app)
    }

    @MainActor private func closeSettings(
        from page: String, done: String, in app: XCUIApplication, line: UInt = #line
    ) {
        app.navigationBars[page].buttons.firstMatch.tap()
        XCTAssertTrue(app.buttons[done].waitForExistence(timeout: 5), line: line)
        app.buttons[done].tap()
        XCTAssertTrue(app.buttons[done].waitForNonExistence(timeout: 5), line: line)
    }

    /// Shows everything the audits find in one run.
    @MainActor private func auditCompletely(_ app: XCUIApplication, inSheet title: String? = nil) throws {
        continueAfterFailure = true
        defer { continueAfterFailure = false }
        try audit(app, inSheet: title)
    }
}
