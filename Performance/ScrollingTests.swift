import XCTest

/// Rests and scrolls on each screen, while `scripts/measure-scrolling.sh` watches the app from outside.
/// Only the workflow "Performance" copies this file into the UI tests, so it doesn't slow down the normal build.
final class ScrollingTests: XCTestCase {
    @MainActor func testScrolling() {
        measureScrolling("today", ["-scene", "ready"])
        measureScrolling("todos", ["-scene", "ready", "-todos", "many"], tab: "To-Dos")
        measureScrolling("today-todos", ["-scene", "ready", "-todos", "many"])
        measureScrolling("today-session", ["-scene", "session"])
        measureScrolling("today-pause", ["-scene", "pause"])
        measureScrolling("today-plan", ["-scene", "session", "-doing", "tidyUp"])
    }

    @MainActor private func measureScrolling(_ name: String, _ arguments: [String], tab: String? = nil) {
        let app = XCUIApplication()
        app.launchArguments = arguments + ["-AppleLanguages", "(en)", "-AppleLocale", "en_US", "-appearance", "light"]
        begin("\(name).launch")
        app.launch()
        if let tab { app.tabBars.buttons[tab].tap() }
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
