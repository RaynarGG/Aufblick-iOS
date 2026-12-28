import AufblickCore
import UIKit
import XCTest

/// Interests, "Not for Me", and the way back. For the app it's about 2 PM, so everything here fits the time of day.
final class IdeaTests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    /// iOS draws nothing for a name it doesn't know, and says nothing. Not checked in the app, see `expectOurAccentColor`.
    @MainActor func testEverySymbolExists() {
        for idea in IdeaCatalog.all { XCTAssertNotNil(UIImage(systemName: idea.symbol), "\(idea.id): \(idea.symbol)") }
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

    /// Hiding one further down gives the main button back to the first one.
    @MainActor func testNotForMeFurtherDown() {
        let app = launch(scene: "ready")
        let ideas = app.buttons.matching(identifier: "idea")
        let first = openIdea(in: app).label, title = ideas.element(boundBy: 1).label
        // Once it's open, its label goes on with the reason.
        let second = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", title)).firstMatch
        second.tap()
        settle(app)
        XCTAssertTrue(second.isSelected)
        hideOpenIdea("Not for Me", in: app)
        XCTAssertTrue(second.waitForNonExistence(timeout: 5))
        XCTAssertEqual(openIdea(in: app).label, first)
        XCTAssertEqual(app.buttons.matching(identifier: "start").count, 1)
        expectUndoInView(in: app)
        capture("en-light-today-second-idea-hidden")
        app.buttons["undoHide"].tap()
        XCTAssertTrue(second.waitForExistence(timeout: 5))
        XCTAssertTrue(second.isSelected)

        // Whoever comes back later starts fresh, and the idea stays hidden.
        hideOpenIdea("Not for Me", in: app)
        XCTAssertTrue(second.waitForNonExistence(timeout: 5))
        XCUIDevice.shared.press(.home)
        XCTAssertTrue(app.wait(for: .runningBackground, timeout: 10))
        app.activate()
        XCTAssertTrue(app.buttons["undoHide"].waitForNonExistence(timeout: 10))
        openPage("Hidden Ideas", in: app)
        XCTAssertTrue(app.buttons["Show Again: \(title)"].exists)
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
        goBack(from: "Hidden Ideas", done: "Done", in: app)
        XCTAssertTrue(app.buttons["Interests"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["Hidden Ideas"].exists)
        app.buttons["Done"].tap()
        XCTAssertTrue(app.buttons["Done"].waitForNonExistence(timeout: 5))
        XCTAssertEqual(openIdea(in: app).label, first)
        XCTAssertFalse(app.buttons["undoHide"].exists)
    }

    @MainActor func testInterests() throws {
        let app = launch(scene: "ready", extra: ["-hidden", "hum"])
        openPage("Interests", in: app)
        try auditCompletely(app, inSheet: "Interests")
        for interest in ["Household", "Music", "Household"] { app.buttons[interest].tap() }
        XCTAssertTrue(app.buttons["Music"].isSelected)
        XCTAssertFalse(app.buttons["Household"].isSelected)
        settle(app)
        capture("en-light-settings-interests")
        closeSettings(from: "Interests", done: "Done", in: app)
        settle(app)
        capture("en-light-today-with-interest")
        // Two fit. One is on top, and the other one waits for the next visit, or there would be none then.
        let practice = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Practice Music for 15 Minutes'")).firstMatch
        let discover = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Discover a New Artist or Genre'")).firstMatch
        let (first, second) = practice.exists ? (practice, discover) : (discover, practice)
        XCTAssertTrue(first.isSelected)
        XCTAssertFalse(second.exists)
        XCUIDevice.shared.press(.home)
        XCTAssertTrue(app.wait(for: .runningBackground, timeout: 10))
        app.activate()
        XCTAssertTrue(second.waitForExistence(timeout: 10))
        XCTAssertTrue(second.isSelected)
        XCTAssertFalse(first.exists)
    }

    /// Nobody is left with an empty screen that says nothing.
    @MainActor func testEverythingHidden() throws {
        let app = launch(scene: "ready", extra: ["-hidden", "all"])
        let showHidden = app.buttons["showHidden"]
        XCTAssertTrue(showHidden.label.hasPrefix("Only hidden ideas fit right now"))
        settle(app)
        capture("en-light-today-everything-hidden")
        // In English like all audits: in German, one of them reported this text as clipped, although the recordings show it
        // complete at every size. Nobody knows why. `testEverythingHiddenInGerman` takes the pictures to look at.
        try auditCompletely(app)
        // Whoever comes straight from Today gets straight back.
        showHidden.tap()
        XCTAssertTrue(app.navigationBars["Hidden Ideas"].waitForExistence(timeout: 5))
        app.navigationBars["Hidden Ideas"].buttons["Done"].tap()
        XCTAssertTrue(app.navigationBars["Hidden Ideas"].waitForNonExistence(timeout: 5))
        XCTAssertFalse(app.staticTexts["settingsNote"].exists)
        showHidden.tap()
        XCTAssertTrue(app.navigationBars["Hidden Ideas"].waitForExistence(timeout: 5))
        settle(app)
        capture("en-light-settings-hidden-ideas-all")
        let showAgain = app.buttons["Show Again: Find Five Shades of Blue"]
        showAgain.tap()
        XCTAssertTrue(showAgain.waitForNonExistence(timeout: 5))
        swipeDownSheet(titled: "Hidden Ideas", in: app)
        XCTAssertTrue(app.navigationBars["Hidden Ideas"].waitForNonExistence(timeout: 5))
        XCTAssertTrue(openIdea(in: app).label.hasPrefix("Find Five Shades of Blue"))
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

    /// Whoever is tired still finds what they like, on every visit. The pictures show all the small ideas that fit at 2 PM.
    @MainActor func testSmallIdeasForATiredPerson() {
        let app = launch(
            scene: "ready", language: "de", appearance: "dark",
            extra: ["-interests", "sport,reading,nature,technology,cooking,art,music", "-hidden", "newMusic"])
        app.buttons["Wenig"].tap()
        let small = [
            "Dich einmal richtig strecken", "Auf einem Bein stehen", "Leise vor dich hin summen", "Ein Buch irgendwo aufschlagen",
            "Aus dem Fenster schauen", "Nach draußen lauschen", "Eine App löschen, die du nie nutzt",
            "Überlegen, wie etwas funktioniert", "An drei Gewürzen riechen", "Im Kopf eine Pizza erfinden",
            "Fünf verschiedene Blautöne finden",
        ]
        var seen: Set<String> = []
        for visit in 1...6 {
            settle(app)
            capture("de-dark-today-low-energy-\(visit)")
            let offered = small.filter { app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", $0)).firstMatch.exists }
            XCTAssertTrue(offered.contains { openIdea(in: app).label.hasPrefix($0) }, openIdea(in: app).label)
            XCTAssertTrue(seen.isDisjoint(with: offered) || seen.count > small.count - 2, "\(offered) again")
            seen.formUnion(offered)
            app.buttons["otherIdeas"].tap()
        }
        XCTAssertEqual(seen, Set(small))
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
        settle(app)
        capture("de-light-today-largest-text-idea-hidden")
        expectUndoInView(in: app)
        for (page, name) in [("Interessen", "interests"), ("Ausgeblendete Ideen", "hidden-ideas")] {
            openPage(page, in: app)
            capture("de-light-settings-\(name)-largest-text")
            closeSettings(from: page, done: "Fertig", in: app)
        }
    }

    /// With large text the menu is below the main button, so the top of the card may be off the screen. Setting out right
    /// afterwards still leads to the top.
    @MainActor func testUndoIsInViewWithLargeText() {
        let app = launch(
            scene: "ready", language: "de", appearance: "dark",
            // An idea that opens the list would leave Today.
            extra: ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityL", "-hidden", "writeToDo"])
        let more = app.buttons["moreAboutIdea"], screen = app.windows.firstMatch.frame
        for _ in 0..<8 where !more.isHittable || more.frame.maxY > screen.height * 0.85 { app.swipeUp(velocity: .slow) }
        settle(app)
        // On until the title is gone, because then the undo row comes in above the screen. The finger rests at the end, so
        // nothing rolls on.
        let distance = more.frame.midY / screen.height - 0.25
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.02, dy: 0.8)).press(
            forDuration: 0, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.02, dy: 0.8 - distance)),
            withVelocity: .slow, thenHoldForDuration: 0.5)
        settle(app)
        capture("de-dark-today-large-text-more")
        XCTAssertLessThan(openIdea(in: app).frame.minY, app.buttons["settings"].frame.maxY)
        more.tap()
        XCTAssertTrue(item("Nicht für mich", in: app).waitForExistence(timeout: 5))
        item("Nicht für mich", in: app).tap()
        XCTAssertTrue(app.buttons["undoHide"].waitForExistence(timeout: 5))
        settle(app)
        capture("de-dark-today-large-text-idea-hidden")
        expectUndoInView(in: app)
        app.buttons["start"].tap()
        XCTAssertTrue(app.buttons["finish"].waitForExistence(timeout: 5))
        settle(app)
        XCTAssertTrue(app.staticTexts["status"].isHittable)
    }

    @MainActor func testEverythingHiddenInGerman() {
        settle(launch(scene: "ready", language: "de", extra: ["-hidden", "all"]))
        capture("de-light-today-everything-hidden")

        let app = launch(scene: "ready", language: "de", extra: largestText + ["-hidden", "all"])
        let showHidden = app.buttons["showHidden"]
        let screen = app.windows.firstMatch.frame
        for _ in 0..<8 where !showHidden.isHittable || showHidden.frame.maxY > screen.height * 0.85 {
            app.swipeUp(velocity: .slow)
        }
        settle(app)
        capture("de-light-today-everything-hidden-largest-text")
        XCTAssertTrue(showHidden.isHittable)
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

    /// Nobody had to scroll there: what happened and the way back are both completely in view.
    @MainActor private func expectUndoInView(in app: XCUIApplication, line: UInt = #line) {
        let undo = app.buttons["undoHide"]
        let text = app.staticTexts.matching(NSPredicate(format: "label IN {'Idea hidden', 'Idee ausgeblendet'}")).firstMatch
        XCTAssertTrue(undo.isHittable, line: line)
        XCTAssertTrue(text.isHittable, line: line)
        XCTAssertGreaterThanOrEqual(text.frame.minY, app.buttons["settings"].frame.maxY, line: line)
        XCTAssertLessThanOrEqual(undo.frame.maxY, app.tabBars.firstMatch.frame.minY, line: line)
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
        goBack(from: page, done: done, in: app)
        XCTAssertTrue(app.navigationBars[page].waitForNonExistence(timeout: 5), line: line)
        XCTAssertTrue(app.buttons[done].waitForExistence(timeout: 5), line: line)
        app.buttons[done].tap()
        XCTAssertTrue(app.buttons[done].waitForNonExistence(timeout: 5), line: line)
    }

    /// The back arrow has no name of its own, and one of the pages has "Done" next to it.
    @MainActor private func goBack(from page: String, done: String, in app: XCUIApplication) {
        app.navigationBars[page].buttons.matching(NSPredicate(format: "label != %@", done)).firstMatch.tap()
    }

    /// Shows everything the audits find in one run.
    @MainActor private func auditCompletely(_ app: XCUIApplication, inSheet title: String? = nil) throws {
        continueAfterFailure = true
        defer { continueAfterFailure = false }
        try audit(app, inSheet: title)
    }
}
