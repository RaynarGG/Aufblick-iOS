import XCTest

/// Walks through the main screens, to see them on a small iPhone and on the oldest iOS that Aufblick supports.
/// Only the workflow "Older iPhones" copies this file into the UI tests, so it doesn't slow down the normal build.
final class OlderIPhoneTests: XCTestCase {
    override func setUp() {
        // One run should show everything that doesn't fit.
        continueAfterFailure = true
    }

    @MainActor func testNormalText() { walk("normal", []) }
    @MainActor func testLargestText() { walk("largest", largestText) }

    /// In German, because its words are longer.
    @MainActor private func walk(_ name: String, _ size: [String]) {
        introduction(name, size)
        today(name, size)
        theWayIn(name, size)
        reminders(name, size)
        toDos(name, size)
        habits(name, size)
        settings(name, size)
    }

    @MainActor private func introduction(_ name: String, _ size: [String]) {
        let app = launch(scene: "firstStart", language: "de", extra: size)
        for (page, button) in [("1-rule", "continue"), ("2-interests", "continue"), ("3-apps", "notNow")] {
            settle(app)
            capture("\(name)-onboarding-\(page)")
            expectInView(app.buttons[button], in: app)
            app.buttons[button].tap()
        }
        XCTAssertTrue(app.buttons["settings"].waitForExistence(timeout: 10))
    }

    @MainActor private func today(_ name: String, _ size: [String]) {
        for (scene, appearance) in [("ready", "light"), ("session", "dark"), ("pause", "system"), ("limit", "system")] {
            let app = launch(scene: scene, toDos: "few", language: "de", appearance: appearance, extra: size)
            expectInView(app.staticTexts["status"], in: app)
            capture("\(name)-today-\(scene)")
            for _ in 0..<(size.isEmpty ? 2 : 6) { app.swipeUp() }
            settle(app)
            capture("\(name)-today-\(scene)-end")
        }
    }

    @MainActor private func theWayIn(_ name: String, _ size: [String]) {
        let app = launch(scene: "ready", toDos: "few", reached: "example", language: "de", extra: size)
        scroll(downTo: app.buttons["startSession"], in: app)
        app.buttons["startSession"].tap()
        XCTAssertTrue(app.buttons["confirmSession"].waitForExistence(timeout: 5))
        settle(app)
        capture("\(name)-session-picker")
        expectInView(app.buttons["confirmSession"], in: app)
        app.buttons["confirmSession"].tap()
        XCTAssertTrue(app.staticTexts["status"].waitForLabel(containing: "Deine Sitzung läuft"))

        let paused = launch(scene: "pause", language: "de", appearance: "system", extra: size)
        let pass = paused.buttons["Notfallpass nutzen"]
        scroll(downTo: pass, in: paused)
        pass.tap()
        XCTAssertTrue(paused.buttons["confirmPass"].waitForExistence(timeout: 5))
        settle(paused)
        capture("\(name)-pass-question")
        expectInView(paused.buttons["confirmPass"], in: paused)
    }

    @MainActor private func reminders(_ name: String, _ size: [String]) {
        let app = launch(
            scene: "ready", toDos: "few", reached: "example", language: "de", extra: size + ["-method", "reminders"])
        scroll(downTo: app.buttons["startSession"], in: app)
        capture("\(name)-reminders-today-end")
        app.buttons["startSession"].tap()
        XCTAssertTrue(app.buttons["confirmReminder"].waitForExistence(timeout: 5))
        settle(app)
        capture("\(name)-reminders-question")
        expectInView(app.buttons["confirmReminder"], in: app)
        app.buttons["confirmReminder"].tap()
        XCTAssertTrue(app.staticTexts["status"].waitForLabel(containing: "Deine Apps sind offen"))
        settle(app)
        capture("\(name)-reminders-open")
    }

    @MainActor private func toDos(_ name: String, _ size: [String]) {
        let app = launch(scene: "ready", toDos: "many", language: "de", extra: size)
        app.tabBars.buttons["To-dos"].tap()
        settle(app)
        capture("\(name)-todos")
        app.any("addToDo").tap()
        app.any("addToDo").typeText("Milch kaufen")
        settle(app)
        capture("\(name)-todos-writing")
        expectInView(app.any("addToDo"), in: app)
        app.any("addToDo").typeText("\n")
        XCTAssertTrue(app.buttons["Milch kaufen"].waitForExistence(timeout: 5))
    }

    @MainActor private func habits(_ name: String, _ size: [String]) {
        for (habits, appearance) in [("empty", "light"), ("many", "dark")] {
            let app = launch(scene: "ready", habits: habits, language: "de", appearance: appearance, extra: size + ["-streak", "3"])
            app.tabBars.buttons["Gewohnheiten"].tap()
            settle(app)
            capture("\(name)-habits-\(habits)")
            expectInView(app.any("addHabit"), in: app)
            guard habits == "many" else { continue }
            let row = app.buttons.matching(identifier: "openHabit").firstMatch
            scroll(downTo: row, in: app)
            row.tap()
            XCTAssertTrue(app.buttons["doneToday"].waitForExistence(timeout: 5))
            settle(app)
            capture("\(name)-habit")
            scroll(downTo: app.any("calendarToday"), in: app)
            capture("\(name)-habit-calendar")
            scroll(downTo: app.buttons["deleteHabit"], in: app)
            capture("\(name)-habit-end")
        }
    }

    @MainActor private func settings(_ name: String, _ size: [String]) {
        let app = launch(scene: "ready", language: "de", extra: size + ["-whatsapp", "installed"])
        app.buttons["settings"].tap()
        XCTAssertTrue(app.buttons["method"].waitForExistence(timeout: 5))
        settle(app)
        capture("\(name)-settings")
        for (label, page, picture) in [
            ("Methode", "Blockiermethode", "method"), ("Interessen", "Interessen", "interests"),
            ("Sticker", "Sticker für WhatsApp", "stickers"),
            ("So funktioniert’s", "So funktioniert’s", "how-it-works"),
            ("Hilfe und Datenschutz", "Hilfe und Datenschutz", "help-and-privacy"),
        ] {
            // The row of the method also names the current one.
            let row = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", label)).firstMatch
            for _ in 0..<8 where !row.isHittable { app.swipeUp(velocity: .slow) }
            row.tap()
            XCTAssertTrue(app.navigationBars[page].waitForExistence(timeout: 5))
            settle(app)
            capture("\(name)-\(picture)")
            app.navigationBars[page].buttons.firstMatch.tap()
            settle(app)
        }
        expectInView(app.buttons["Fertig"], in: app)
    }

    @MainActor private func expectInView(_ element: XCUIElement, in app: XCUIApplication, line: UInt = #line) {
        XCTAssertTrue(element.isHittable, "\(element) can't be tapped", line: line)
        XCTAssertTrue(app.frame.contains(element.frame), "\(element.frame) in \(app.frame)", line: line)
    }
}
