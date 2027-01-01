import XCTest

/// Temporary, see `taps.yml`: ticks a category in Apple's picker, confirms, and opens it again.
final class TapTests: XCTestCase {
    @MainActor func testPickerAlone() { tickAndReturn([], "alone") }
    @MainActor func testPickerWithMadeUpApps() { tickAndReturn(["-picks", "tooMany"], "made-up") }

    @MainActor private func tickAndReturn(_ extra: [String], _ name: String) {
        let app = launch(scene: "ready", extra: extra)
        app.buttons["settings"].tap()
        let bar = app.navigationBars["Choose Activities"]
        for turn in ["first", "second"] {
            if turn == "first" || extra.isEmpty {
                app.buttons["Change Protected Apps"].tap()
            } else {
                app.alerts.buttons["Back to Selection"].tap()
            }
            XCTAssertTrue(bar.waitForExistence(timeout: 30))
            settle(app)
            settle(app)
            if turn == "first" {
                app.buttons["Games"].firstMatch.coordinate(withNormalizedOffset: CGVector(dx: 0, dy: 0.5))
                    .withOffset(CGVector(dx: 12, dy: 0)).tap()
                settle(app)
            }
            capture("\(name)-\(turn)")
            bar.buttons.matching(NSPredicate(format: "identifier != 'ActivityPickerCancelButton'")).firstMatch.tap()
            settle(app)
            settle(app)
        }
    }
}
