import XCTest

/// Rests and scrolls on each screen, while `scripts/measure-scrolling.sh` watches the app from outside.
/// Only the workflow "Performance" copies this file into the UI tests, so it doesn't slow down the normal build.
final class ScrollingTests: XCTestCase {
    @MainActor func testScrolling() {
        measureScrolling("today", ["-scene", "ready"])
        measureScrolling("todos", ["-scene", "ready", "-todos", "many"], tab: "To-Dos")
        measureScrolling("habits", ["-scene", "ready", "-habits", "many", "-streak", "3"], tab: "Habits")
        measureScrolling("habit", ["-scene", "ready", "-habits", "many"], tab: "Habits", row: "openHabit")
        measureScrolling("today-todo", ["-scene", "ready", "-todos", "many"])
        measureScrolling("today-session", ["-scene", "session"])
        measureScrolling("today-pause", ["-scene", "pause"])
        measureScrolling("today-plan", ["-scene", "session", "-doing", "tidyUp"])
        measureTheWait()
        measureTheStickers()
    }

    /// Only at rest: the page fits on the screen, and dragging it down would close the settings.
    @MainActor private func measureTheStickers() {
        let app = XCUIApplication()
        app.launchArguments = [
            "-scene", "ready", "-whatsapp", "installed", "-AppleLanguages", "(en)", "-AppleLocale", "en_US", "-appearance", "light",
        ]
        begin("stickers.launch")
        app.launch()
        app.buttons["settings"].tap()
        app.buttons["Stickers for WhatsApp"].tap()
        XCTAssertTrue(app.buttons["addStickers"].waitForExistence(timeout: 10))
        Thread.sleep(forTimeInterval: 4)
        begin("stickers.idle")
        Thread.sleep(forTimeInterval: 14)
        begin("stickers.end")
        Thread.sleep(forTimeInterval: 2)
    }

    /// Nothing moves while the start button waits. In the app it's over after 5 seconds, which is too short to measure
    /// anything.
    @MainActor private func measureTheWait() {
        let app = XCUIApplication()
        app.launchArguments = [
            "-scene", "ready", "-wait", "600", "-AppleLanguages", "(en)", "-AppleLocale", "en_US", "-appearance", "light",
        ]
        begin("picker.launch")
        app.launch()
        app.buttons["startSession"].tap()
        XCTAssertTrue(app.buttons["confirmSession"].waitForExistence(timeout: 10))
        Thread.sleep(forTimeInterval: 4)
        begin("picker.wait")
        Thread.sleep(forTimeInterval: 14)
        begin("picker.end")
        Thread.sleep(forTimeInterval: 2)
    }

    @MainActor private func measureScrolling(_ name: String, _ arguments: [String], tab: String? = nil, row: String? = nil) {
        let app = XCUIApplication()
        app.launchArguments = arguments + ["-AppleLanguages", "(en)", "-AppleLocale", "en_US", "-appearance", "light"]
        begin("\(name).launch")
        app.launch()
        if let tab { app.tabBars.buttons[tab].tap() }
        if let row { app.buttons.matching(identifier: row).firstMatch.tap() }
        Thread.sleep(forTimeInterval: 4)

        // Nobody touches the screen, so the app should have next to nothing to do.
        begin("\(name).idle")
        Thread.sleep(forTimeInterval: 14)

        begin("\(name).scroll")
        let low = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.75))
        let high = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.3))
        for _ in 0..<4 {
            low.press(forDuration: 0.02, thenDragTo: high, withVelocity: .fast, thenHoldForDuration: 0)
            high.press(forDuration: 0.02, thenDragTo: low, withVelocity: .fast, thenHoldForDuration: 0)
        }
        begin("\(name).end")
        Thread.sleep(forTimeInterval: 2)
    }

    /// Tells the script outside what happens now. Programs in the simulator can write to the Mac's files.
    private func begin(_ phase: String) {
        NSLog("PHASE %@", phase)
        try? phase.write(toFile: "/tmp/aufblick-phase", atomically: true, encoding: .utf8)
    }
}
