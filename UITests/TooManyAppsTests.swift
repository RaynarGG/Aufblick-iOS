import XCTest

/// More single apps than iOS closes at once. The simulator has no real tokens, so these tests open Apple's picker and then
/// count made-up ones as chosen (`DebugPicker`). They show what Aufblick does with too many, not what iOS does.
final class TooManyAppsTests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    /// Nothing is saved, and the way back leads right into the picker.
    @MainActor func testTheEarlierChoiceStays() {
        let app = launch(scene: "ready", extra: ["-picks", "tooMany"])
        app.buttons["settings"].tap()
        app.buttons["Change Protected Apps"].tap()
        let alert = app.alerts["That’s a Few Too Many"]
        for isFirst in [true, false] {
            XCTAssertTrue(picker(in: app).waitForExistence(timeout: 20))
            settle(app)
            if isFirst {
                // The circle. The rest of the row only shows what the category contains.
                app.buttons["Games"].firstMatch.coordinate(withNormalizedOffset: CGVector(dx: 0, dy: 0.5))
                    .withOffset(CGVector(dx: 12, dy: 0)).tap()
                settle(app)
            }
            // The second time it has to look the same.
            capture("en-light-picker-\(isFirst ? "ticked" : "again")")
            confirmPicker(in: app)
            XCTAssertTrue(alert.waitForExistence(timeout: 10))
            settle(app)
            if isFirst {
                capture("en-light-settings-too-many")
                alert.buttons["Back to Selection"].tap()
            } else {
                alert.buttons["Not Now"].tap()
            }
            XCTAssertTrue(alert.waitForNonExistence(timeout: 5))
        }
        settle(app)
        XCTAssertFalse(app.staticTexts["settingsNote"].label.contains("50"))
        XCTAssertTrue(app.buttons["Change Protected Apps"].isEnabled)
    }

    /// Whoever hasn't chosen any stays in the introduction.
    @MainActor func testInTheIntroduction() {
        for (appearance, extra, name) in [("dark", [], ""), ("light", largestText, "-largest-text")] {
            let app = launch(
                scene: "firstStart", language: "de", appearance: appearance, extra: ["-picks", "tooMany"] + extra)
            for _ in 0..<2 {
                app.buttons["continue"].tap()
                settle(app)
            }
            app.buttons["chooseApps"].tap()
            confirmPicker(in: app)
            let alert = app.alerts["Das sind ein paar zu viele"]
            XCTAssertTrue(alert.waitForExistence(timeout: 10))
            settle(app)
            capture("de-\(appearance)-onboarding-too-many\(name)")
            XCTAssertTrue(alert.buttons["Zurück zur Auswahl"].isHittable)
            alert.buttons["Doch nicht"].tap()
            XCTAssertTrue(alert.waitForNonExistence(timeout: 5))
            settle(app)
            XCTAssertTrue(app.buttons["notNow"].isHittable)
        }
    }

    /// During a break, the earlier apps count too, although they may be void. The old choice stays, Aufblick says why it's too
    /// much, and goes on asking.
    @MainActor func testTogetherWithTheEarlierOnes() {
        for language in ["en", "de"] {
            let app = launch(scene: "withdrawn", language: language, appearance: "system", extra: ["-picks", "asManyAsFit"])
            app.buttons["chooseApps"].tap()
            confirmPicker(in: app)
            let alert = app.alerts.firstMatch
            XCTAssertTrue(alert.waitForExistence(timeout: 10))
            let message = language == "de" ? "zählen deine bisherigen mit" : "your earlier ones count too"
            XCTAssertTrue(alert.staticTexts.element(boundBy: 1).label.contains(message))
            settle(app)
            capture("\(language)-dark-today-too-many-with-earlier")
            alert.buttons[language == "de" ? "Doch nicht" : "Not Now"].tap()
            XCTAssertTrue(alert.waitForNonExistence(timeout: 5))
            settle(app)
            scroll(downTo: app.buttons["chooseApps"], in: app)
            XCTAssertTrue(app.buttons["chooseApps"].isHittable)
        }
    }

    /// Stored by a version that didn't count. Aufblick notices it without being asked, and a shorter list ends it, even during a
    /// break.
    @MainActor func testAStoredListThatIsTooLong() throws {
        let app = launch(scene: "pause", appearance: "system", extra: ["-apps", "tooMany", "-picks", "example"])
        app.buttons["settings"].tap()
        let note = app.staticTexts["settingsNote"]
        XCTAssertTrue(note.waitForLabel(containing: "more than 50", timeout: 5))
        XCTAssertTrue(app.buttons["chooseAppsInSettings"].isEnabled)
        settle(app)
        capture("en-dark-settings-too-many-stored")
        app.buttons["Done"].tap()
        XCTAssertTrue(note.waitForNonExistence(timeout: 5))
        scroll(downTo: app.buttons["chooseApps"], in: app)
        capture("en-dark-today-too-many-stored")
        try audit(app)
        app.buttons["chooseApps"].tap()
        XCTAssertTrue(app.buttons["chooseApps"].waitForNonExistence(timeout: 5))
        app.buttons["settings"].tap()
        XCTAssertTrue(note.waitForLabel(containing: "a break stays a break", timeout: 5))
    }

    @MainActor func testAStoredListInGerman() {
        let tooMany = ["-apps", "tooMany"]
        for (name, extra) in [("", []), ("-largest-text", largestText)] {
            let app = launch(scene: "ready", language: "de", extra: tooMany + extra)
            scroll(downTo: app.buttons["chooseApps"], in: app)
            XCTAssertTrue(app.buttons["chooseApps"].isHittable)
            capture("de-light-today-too-many-stored\(name)")
            app.buttons["settings"].tap()
            XCTAssertTrue(app.staticTexts["settingsNote"].waitForExistence(timeout: 5))
            settle(app)
            capture("de-light-settings-too-many-stored\(name)")
        }
    }

    /// Taps the checkmark in Apple's picker. It loads slowly, and its title stays English.
    @MainActor private func confirmPicker(in app: XCUIApplication, line: UInt = #line) {
        let buttons = picker(in: app).buttons.matching(NSPredicate(format: "identifier != 'ActivityPickerCancelButton'"))
        XCTAssertTrue(buttons.firstMatch.waitForExistence(timeout: 20), line: line)
        settle(app)
        buttons.firstMatch.tap()
    }

    @MainActor private func picker(in app: XCUIApplication) -> XCUIElement { app.navigationBars["Choose Activities"] }
}
