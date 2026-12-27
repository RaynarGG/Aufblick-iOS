import XCTest

/// Rests on a running session with different ways to draw the ring and the countdown (`ring-experiment.py`).
final class RingTests: XCTestCase {
    @MainActor func testResting() {
        rest("ready", ["-scene", "ready"])
        for (ring, countdown) in [
            ("none", "none"), ("timer", "text"), ("timer", "none"), ("none", "text"), ("still", "none"),
            ("every10", "none"), ("fixedStart", "none"), ("task", "none"), ("task", "task"),
        ] {
            rest("ring-\(ring).countdown-\(countdown)", ["-scene", "session", "-ring", ring, "-countdown", countdown])
        }
    }

    @MainActor private func rest(_ name: String, _ arguments: [String]) {
        let app = XCUIApplication()
        app.launchArguments = arguments + ["-AppleLanguages", "(en)", "-AppleLocale", "en_US", "-appearance", "light"]
        begin("\(name).launch")
        app.launch()
        Thread.sleep(forTimeInterval: 15)
        begin("\(name).idle")
        Thread.sleep(forTimeInterval: 15)
        begin("\(name).end")
        Thread.sleep(forTimeInterval: 1)
    }

    private func begin(_ phase: String) {
        NSLog("PHASE %@", phase)
        try? phase.write(toFile: "/tmp/aufblick-phase", atomically: true, encoding: .utf8)
    }
}
