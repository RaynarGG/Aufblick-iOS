import UIKit
import XCTest

/// What all UI tests share: starting the app in a certain state, taking pictures and auditing.
extension XCTestCase {
    /// `title` is the text that is there once the app has started: Waddle's line, except on the later pages of the
    /// introduction. `wait` is how many seconds someone has to think before the apps open, and `nil` leaves it as it really is.
    /// `timeZone` decides which time it is for the app.
    @MainActor @discardableResult
    func launch(
        scene: String, toDos: String = "empty", habits: String = "empty", reached: String = "nothing", language: String = "en",
        appearance: String = "light", wait: Int? = 0, extra: [String] = [],
        timeZone: String? = nil, title: String = "status"
    ) -> XCUIApplication {
        let app = XCUIApplication()
        // The ideas depend on the time of day, so for the app it's always between 2 and 3 PM.
        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = .gmt
        let offset = 14 - utc.component(.hour, from: .now)
        app.launchEnvironment = ["TZ": timeZone ?? (offset < 0 ? "Etc/GMT+\(-offset)" : "Etc/GMT-\(offset)")]
        app.launchArguments = [
            "-scene", scene,
            "-todos", toDos,
            "-habits", habits,
            "-reached", reached,
            "-appearance", appearance,
            "-AppleLanguages", "(\(language))",
            "-AppleLocale", language == "de" ? "de_DE" : "en_US",
        ] + (wait.map { ["-wait", "\($0)"] } ?? []) + extra
        app.launch()
        XCTAssertTrue(app.staticTexts[title].waitForExistence(timeout: 15))
        return app
    }

    @MainActor func capture(_ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    /// Our accent color is orange. When something asks UIKit for a color or an image while the app is still starting, iOS
    /// shows its own blue everywhere instead, and no other test notices.
    @MainActor func expectOurAccentColor() throws {
        let picture = try XCTUnwrap(XCUIScreen.main.screenshot().image.cgImage), width = 300, height = 650
        let small = try XCTUnwrap(CGContext(
            data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        small.draw(picture, in: CGRect(x: 0, y: 0, width: width, height: height))
        let bytes = try XCTUnwrap(small.data).assumingMemoryBound(to: UInt8.self)
        let blue = stride(from: 0, to: width * height * 4, by: 4).filter {
            bytes[$0] < 60 && (100..<190).contains(bytes[$0 + 1]) && bytes[$0 + 2] > 200
        }
        XCTAssertLessThan(blue.count, 25)
    }

    /// Gives animations a moment to finish.
    @MainActor func settle(_ app: XCUIApplication) {
        XCTAssertFalse(app.staticTexts["never"].waitForExistence(timeout: 1))
    }

    /// Puts the app into the background. Once, a simulator ignored the home button: in the recording, the app simply went on.
    /// So whoever is still there presses it a second time, as people do.
    @MainActor func leave(_ app: XCUIApplication, line: UInt = #line) {
        XCUIDevice.shared.press(.home)
        if app.wait(for: .runningBackground, timeout: 10) { return }
        if app.state == .runningForeground { XCUIDevice.shared.press(.home) }
        XCTAssertTrue(app.wait(for: .runningBackground, timeout: 10), "Still in state \(app.state.rawValue)", line: line)
    }

    /// Swipes a to-do away. A long swipe deletes it at once, a short one shows the button. On a slow Mac, the simulator once
    /// lost the swipe and the row never moved, so if nothing has happened at all, it swipes once more.
    @MainActor func delete(_ toDo: XCUIElement, in app: XCUIApplication, line: UInt = #line) {
        let button = app.buttons["Delete"]
        for _ in 0..<2 {
            toDo.swipeLeft()
            if button.waitForExistence(timeout: 2) { button.tap() }
            if toDo.waitForNonExistence(timeout: 5) { return }
        }
        XCTFail("Still there after two swipes", line: line)
    }

    /// Scrolls until a tap really gets there. `isHittable` is satisfied with a part of a button, even behind the tab bar or at
    /// the lower edge of the screen, where the tap goes elsewhere.
    @MainActor func scroll(downTo element: XCUIElement, in app: XCUIApplication, line: UInt = #line) {
        let tabBar = app.tabBars.firstMatch
        let bottom = tabBar.exists ? tabBar.frame.minY : app.frame.height - 40
        for _ in 0..<15 {
            // With large text, rows further down don't exist before they come into view.
            let top = element.exists && element.isHittable ? element.frame.minY : nil
            if top != nil, element.frame.maxY <= bottom { break }
            // Slowly, or a row can fly past.
            app.swipeUp(velocity: .slow)
            // The end of the page.
            if let top, abs(element.frame.minY - top) < 1 { break }
        }
        // Otherwise a test could take a picture of something else and pass.
        XCTAssertTrue(element.exists, "Not on the page", line: line)
        settle(app)
    }

    /// Every day has other ideas, and longer ones push this button behind the tab bar.
    @MainActor func showOtherIdeas(in app: XCUIApplication) {
        scroll(downTo: app.buttons["otherIdeas"], in: app)
        app.buttons["otherIdeas"].tap()
    }

    /// Contrast is computed from the palette instead: the audit misjudges text on gradients.
    /// iOS itself limits how large the text in a navigation bar gets. Only that is let through, in a sheet or where a screen
    /// has text in its bar.
    @MainActor func audit(_ app: XCUIApplication, inSheet title: String? = nil, hasTextInBar: Bool = false) throws {
        // One by one, because each audit has to finish within a fixed time, and two at once took too long on a busy Mac.
        for check: XCUIAccessibilityAuditType in [.hitRegion, .sufficientElementDescription, .dynamicType, .textClipped] {
            if let title { pullUpSheet(titled: title, in: app) }
            do {
                try perform(check, in: app, hasTextInBar: hasTextInBar || title != nil)
            } catch let error as NSError where error.domain == "com.apple.dt.XCTest.XCTFuture" && error.code == 1000 {
                // Once, an audit didn't answer for a minute, although the app was fine. That's no result, so it has to give
                // one now. What an audit finds is never thrown, so none of it gets lost here.
                try perform(check, in: app, hasTextInBar: hasTextInBar || title != nil)
            }
        }
    }

    @MainActor private func perform(_ check: XCUIAccessibilityAuditType, in app: XCUIApplication, hasTextInBar: Bool) throws {
        // The name shows in the steps which one it was.
        try XCTContext.runActivity(named: "Audit \(check.rawValue)") { _ in
            try app.performAccessibilityAudit(for: check) { issue in
                // The error doesn't say which element it was.
                XCTContext.runActivity(named: "Found: \(issue.compactDescription) \(issue.element?.description ?? "")") { _ in }
                guard hasTextInBar, check == .dynamicType, let label = issue.element?.label else { return false }
                return app.navigationBars.descendants(matching: .any)[label].exists
            }
        }
    }

    /// The audit tries every text size. A sheet that jumps from half to full height meanwhile makes it report text as
    /// clipped that is complete at every size.
    @MainActor private func pullUpSheet(titled title: String, in app: XCUIApplication) {
        // Not every sheet has a bar.
        let bar = app.navigationBars[title].exists ? app.navigationBars[title] : app.staticTexts[title]
        let top = app.frame.height * 0.2
        for _ in 0..<3 where bar.frame.minY > top {
            bar.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
                .press(forDuration: 0.1, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.05)))
            settle(app)
        }
        XCTAssertLessThan(bar.frame.minY, top)
    }

    @MainActor func swipeDownSheet(titled title: String, in app: XCUIApplication) {
        app.navigationBars[title].coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
            .press(forDuration: 0.1, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.98)))
    }
}

/// Launch arguments, for `extra`.
let largestText = ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]

extension XCUIApplication {
    /// A field that can grow is a text view, others are text fields. The tests needn't know.
    @MainActor func any(_ identifier: String) -> XCUIElement {
        descendants(matching: .any).matching(identifier: identifier).firstMatch
    }
}

extension XCUIElement {
    @MainActor func waitForLabel(containing text: String, timeout: TimeInterval = 15) -> Bool {
        let predicate = NSPredicate(format: "label CONTAINS %@", text)
        return XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: predicate, object: self)], timeout: timeout) == .completed
    }

    @MainActor func waitForLabel(otherThan text: String, timeout: TimeInterval) -> Bool {
        let predicate = NSPredicate(format: "label != %@", text)
        return XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: predicate, object: self)], timeout: timeout) == .completed
    }

    @MainActor func waitUntilEnabled(timeout: TimeInterval) -> Bool {
        let predicate = NSPredicate(format: "isEnabled == true")
        return XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: predicate, object: self)], timeout: timeout) == .completed
    }
}
