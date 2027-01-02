import XCTest

/// The stickers for WhatsApp. The simulator has none, so `-whatsapp` stands in for it. Whether the real one takes the pack is for
/// the test on an iPhone.
final class StickerTests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    @MainActor func testAddingThem() throws {
        let app = openStickers(launch(scene: "ready", extra: ["-whatsapp", "installed"]))
        let stickers = app.descendants(matching: .any).matching(identifier: "sticker")
        XCTAssertEqual(stickers.count, 13)
        XCTAssertEqual(stickers.element(boundBy: 0).label, "Waddle waves hello")
        XCTAssertTrue(app.any("stickersNote").label.contains("asks whether"))
        XCTAssertTrue(app.any("stickersFirst").label.contains("Start a session on Today"))
        capture("en-light-stickers")
        try audit(app, inSheet: "Stickers for WhatsApp")
        // If the files didn't arrive as they are, or the pasteboard stayed empty, the app stops here and nothing opens.
        app.buttons["addStickers"].tap()
        let opened = XCUIApplication(bundleIdentifier: "com.apple.Preferences")
        XCTAssertTrue(opened.wait(for: .runningForeground, timeout: 30))
        XCTAssertTrue(app.wait(for: .runningBackground, timeout: 10))
        // Or the way back to it stands next to the clock in all later tests.
        opened.terminate()
        XCUIDevice.shared.press(.home)
    }

    @MainActor func testWhenWhatsAppDoesNotOpen() throws {
        let app = openStickers(launch(scene: "session", extra: ["-whatsapp", "refused"]))
        XCTAssertFalse(app.any("stickersFirst").exists)
        app.buttons["addStickers"].tap()
        XCTAssertTrue(app.any("stickersFailed").waitForExistence(timeout: 10))
        XCTAssertTrue(app.buttons["addStickers"].isHittable)
        settle(app)
        capture("en-light-stickers-failed")
        try audit(app, inSheet: "Stickers for WhatsApp")
    }

    @MainActor func testWithoutWhatsApp() throws {
        let app = openStickers(launch(scene: "ready", extra: ["-whatsapp", "late"]))
        XCTAssertTrue(app.any("stickersMissing").exists)
        XCTAssertFalse(app.buttons["addStickers"].exists)
        XCTAssertFalse(app.any("stickersFirst").exists)
        capture("en-light-stickers-without-whatsapp")
        try audit(app, inSheet: "Stickers for WhatsApp")
        // Someone installs it and comes back.
        leave(app)
        app.activate()
        XCTAssertTrue(app.buttons["start"].waitForExistence(timeout: 10))
        openStickers(app)
        XCTAssertTrue(app.buttons["addStickers"].exists)
        XCTAssertFalse(app.any("stickersMissing").exists)
    }

    /// The way to a protected WhatsApp depends on what the apps are doing, also while the page is open.
    @MainActor func testTheWayToAProtectedWhatsApp() {
        let installed = ["-whatsapp", "installed"]
        for (extra, scene, text) in [
            (installed, "limit", "again tomorrow"), (installed + ["-method", "reminders"], "ready", "Tap Open Your Apps"),
        ] {
            let app = openStickers(launch(scene: scene, appearance: "system", extra: extra))
            XCTAssertTrue(app.any("stickersFirst").label.contains(text), app.any("stickersFirst").label)
        }
        // Another method counts once the settings close, and that happens on the way to WhatsApp.
        let changed = launch(scene: "session", extra: installed + ["-method", "reminders"])
        changed.buttons["settings"].tap()
        changed.buttons["method"].tap()
        XCTAssertTrue(changed.any("chooseTime").waitForExistence(timeout: 5))
        settle(changed)
        changed.any("chooseTime").tap()
        changed.navigationBars["Blocking Method"].buttons.firstMatch.tap()
        XCTAssertTrue(openStickers(changed).any("stickersFirst").label.contains("Start a session on Today"))

        // Nothing is protected.
        XCTAssertFalse(openStickers(launch(scene: "setup", extra: installed)).any("stickersFirst").exists)

        let app = openStickers(launch(scene: "waking", appearance: "system", extra: installed))
        let hint = app.any("stickersFirst")
        XCTAssertTrue(hint.label.contains("You can start a session again at"), hint.label)
        XCTAssertTrue(hint.waitForLabel(containing: "Start a session on Today", timeout: 90))
    }

    @MainActor func testInGerman() {
        let installed = ["-whatsapp", "installed"]
        for appearance in ["light", "dark"] {
            openStickers(launch(scene: "ready", language: "de", appearance: appearance, extra: installed))
            capture("de-\(appearance)-stickers")
        }
        openStickers(launch(scene: "pause", language: "de", appearance: "system", extra: installed))
        capture("de-night-stickers-pause")
        openStickers(launch(scene: "ready", language: "de", appearance: "dark", extra: ["-whatsapp", "missing"]))
        capture("de-dark-stickers-without-whatsapp")
    }

    @MainActor func testWithLargestText() {
        let app = openStickers(launch(scene: "ready", language: "de", extra: largestText + ["-whatsapp", "refused"]))
        capture("de-light-stickers-largest-text")
        let button = app.buttons["addStickers"]
        scroll(downTo: button, in: app)
        capture("de-light-stickers-largest-text-end")
        button.tap()
        XCTAssertTrue(app.any("stickersFailed").waitForExistence(timeout: 10))
        scroll(downTo: button, in: app)
        XCTAssertTrue(app.windows.firstMatch.frame.contains(button.frame))
        capture("de-light-stickers-failed-largest-text")
    }

    @MainActor @discardableResult
    private func openStickers(_ app: XCUIApplication, line: UInt = #line) -> XCUIApplication {
        if !app.staticTexts["settingsNote"].exists { app.buttons["settings"].tap() }
        XCTAssertTrue(app.staticTexts["settingsNote"].waitForExistence(timeout: 5), line: line)
        settle(app)
        let row = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Sticker'")).firstMatch
        scroll(downTo: row, in: app, line: line)
        row.tap()
        XCTAssertTrue(app.any("sticker").waitForExistence(timeout: 5), line: line)
        // The pictures need a moment, too.
        settle(app)
        return app
    }
}
