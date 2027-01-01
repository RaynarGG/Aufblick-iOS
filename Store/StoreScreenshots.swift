import XCTest

/// Takes the pictures for the App Store: the real app, with friendly invented to-dos.
/// Only the workflow "Store screenshots" copies this file into the UI tests, so it doesn't slow down the normal build.
final class StoreScreenshots: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    @MainActor func testGerman() { takeAll("de") }
    @MainActor func testEnglish() { takeAll("en") }

    /// The names begin with the order in the store. `scripts/store-screenshots.py` puts the captions above them.
    @MainActor private func takeAll(_ language: String) {
        let toDos = language == "de" ? "To-dos" : "To-Dos"

        // The idea on top is chosen by hiding the others that would fit, so the picture is the same every day.
        let onToday = Set(["freshAir", "practiceMusic", "sendMessage"])
        let hidden = morningIdeas.subtracting(onToday).sorted().joined(separator: ",")
        var app = open("ready", language, extra: ["-hidden", hidden])
        capture("\(language)-1-today")

        app = open("ready", language)
        scroll(downTo: app.buttons["startSession"], in: app)
        app.buttons["startSession"].tap()
        XCTAssertTrue(app.buttons["confirmSession"].waitForExistence(timeout: 5))
        app.buttons.matching(identifier: "afterwards").element(boundBy: 1).tap()
        settle(app)
        capture("\(language)-2-session")

        open("pause", language, extra: ["-afterwards", "toDo"])
        capture("\(language)-3-break")

        app = open("ready", language)
        // A slow Mac once lost the tap, and the picture showed the wrong tab.
        for _ in 0..<2 where !app.any("addToDo").waitForExistence(timeout: 3) { app.tabBars.buttons[toDos].tap() }
        XCTAssertTrue(app.any("addToDo").waitForExistence(timeout: 5))
        settle(app)
        capture("\(language)-4-to-dos")

        app = open("ready", language, extra: ["-interests", "music,nature,social"])
        app.buttons["settings"].tap()
        let interests = language == "de" ? "Interessen" : "Interests"
        app.buttons[interests].tap()
        XCTAssertTrue(app.navigationBars[interests].waitForExistence(timeout: 5))
        settle(app)
        capture("\(language)-5-interests")

        app = open("ready", language)
        app.buttons["settings"].tap()
        // The budget belongs to the blocking method.
        XCTAssertTrue(app.buttons["method"].waitForExistence(timeout: 5))
        app.buttons["method"].tap()
        XCTAssertTrue(app.steppers.firstMatch.waitForExistence(timeout: 5))
        settle(app)
        capture("\(language)-6-settings")
    }

    @MainActor @discardableResult
    private func open(_ scene: String, _ language: String, extra: [String] = []) -> XCUIApplication {
        // Early in a minute, or the times in the picture would already belong to the next one.
        let second = Calendar(identifier: .gregorian).component(.second, from: .now)
        if second > 5 { Thread.sleep(forTimeInterval: Double(60 - second)) }
        // The break has to turn the app dark by itself.
        let app = launch(
            scene: scene, toDos: "many", language: language, appearance: scene == "pause" ? "system" : "light", extra: extra,
            timeZone: whereItIsNineFortyOne)
        settle(app)
        return app
    }

    /// The status bar says 9:41, so the times in the app have to match it.
    private var whereItIsNineFortyOne: String {
        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = .gmt
        let now = utc.dateComponents([.hour, .minute], from: .now)
        var minutes = 9 * 60 + 41 - (now.hour ?? 0) * 60 - (now.minute ?? 0)
        if minutes < -11 * 60 { minutes += 24 * 60 }
        return String(format: "GMT%@%02d%02d", minutes < 0 ? "-" : "+", abs(minutes) / 60, abs(minutes) % 60)
    }

    /// Names of ideas that fit a morning. Ones that are missing here could show up in the first picture.
    private var morningIdeas: Set<String> {
        [
            "freshAir", "pushUps", "drinkWater", "slowBreaths", "writeToDo", "sendMessage", "workOut", "run", "readPages",
            "practiceMusic", "techTutorial", "cookSomethingNew", "createSomething", "timeOutdoors", "photoOutside", "getTogether",
            "tidyUp", "laundry", "dishes", "cleanSurface", "trash", "declutter", "stretch", "balance", "hum", "randomPage",
            "lookFar", "listenOutside", "deleteApp", "howItWorks", "smellSpices", "shadesOfBlue",
        ]
    }
}
