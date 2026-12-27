import XCTest

/// Rests on a running session with different ways to draw the ring and the countdown (`ring-experiment.py`).
final class RingTests: XCTestCase {
    @MainActor func testResting() {
        rest("ready", ["-scene", "ready"])
        for root in ["none", "noFuture", "explicit"] {
            for (ring, countdown) in [("timer", "none"), ("none", "text")] {
                rest(
                    "root-\(root).ring-\(ring).countdown-\(countdown)",
                    ["-scene", "session", "-root", root, "-ring", ring, "-countdown", countdown])
            }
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
