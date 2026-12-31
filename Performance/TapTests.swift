import os
import XCTest

/// Temporary, see `taps.yml`: the first steps of `testChoosingWithLargestText`, each time in an app that has just started,
/// and then a few times more in the same one.
final class TapTests: XCTestCase {
    private let log = Logger(subsystem: "aufblick.taps", category: "test")

    override func setUp() { continueAfterFailure = true }

    @MainActor func testLight() { tapAgainAndAgain("light") }
    @MainActor func testDark() { tapAgainAndAgain("dark") }

    @MainActor private func tapAgainAndAgain(_ appearance: String) {
        let app = launch(scene: "ready", toDos: "few", language: "de", appearance: appearance, extra: largestText)
        scroll(downTo: app.buttons["startSession"], in: app)
        for turn in ["fresh", "again", "again", "again"] {
            let start = app.buttons["startSession"], confirm = app.buttons["confirmSession"]
            log.log("test: tap \(turn, privacy: .public)")
            start.tap()
            if confirm.waitForExistence(timeout: 5) {
                log.log("test: opened \(turn, privacy: .public)")
            } else {
                capture("missed-\(appearance)-\(turn)")
                let isLate = confirm.waitForExistence(timeout: 10)
                log.log("test: MISSED \(turn, privacy: .public), \(isLate ? "only late" : "not after 15 s", privacy: .public)")
                XCTFail("Missed, late: \(isLate)")
                if !isLate {
                    start.tap()
                    let second = confirm.waitForExistence(timeout: 5)
                    log.log("test: second tap \(second ? "worked" : "MISSED too", privacy: .public)")
                    if !second { return }
                }
            }
            settle(app)
            app.buttons["Doch nicht"].firstMatch.tap()
            XCTAssertTrue(confirm.waitForNonExistence(timeout: 10))
            settle(app)
        }
    }
}
