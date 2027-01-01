import Foundation
import Testing
@testable import AufblickCore

/// Stands in for Apple's selection, whose tokens only exist on an iPhone.
struct Choice: ProtectedChoice, ExpressibleByArrayLiteral {
    var applicationTokens: Set<String> = []
    var categoryTokens: Set<String> = []
    var webDomainTokens: Set<String> = []

    init(apps: Set<String> = [], categories: Set<String> = [], websites: Set<String> = []) {
        applicationTokens = apps
        categoryTokens = categories
        webDomainTokens = websites
    }

    init(arrayLiteral apps: String...) { self.init(apps: Set(apps)) }
}

private func many(_ count: Int, _ name: String = "a") -> Set<String> { Set((0..<count).map { "\(name)\($0)" }) }

/// iOS closes up to 50 single apps and 50 websites at once. With more, developers report, it closes none and says nothing.
@Suite struct ProtectedChoiceTests {
    @Test func fiftyFitAndOneMoreDoesNot() {
        #expect(Choice(apps: many(50)).fits)
        #expect(!Choice(apps: many(51)).fits)
        #expect(Choice(websites: many(50)).fits)
        #expect(!Choice(websites: many(51)).fits)
    }

    @Test func appsAndWebsitesCountOnTheirOwn() {
        #expect(Choice(apps: many(50), websites: many(50)).fits)
        #expect(!Choice(apps: many(50), websites: many(51)).fits)
    }

    @Test func categoriesDoNotCount() {
        #expect(Choice(apps: many(50), categories: many(60), websites: many(50)).fits)
    }

    @Test func addingKeepsEverythingOnce() {
        let both = Choice(apps: ["a", "b"], categories: ["c"], websites: ["w"])
            .adding(Choice(apps: ["b", "d"], categories: ["e"], websites: ["x"]))
        #expect(both == Choice(apps: ["a", "b", "d"], categories: ["c", "e"], websites: ["w", "x"]))
        #expect(both.count == 7)
    }

    /// From before Aufblick counted. What was too long never closed anything, and with it no other choice would ever fit.
    @Test func whatNeverFitIsReplacedAndTheRestStays() {
        let before = Choice(apps: many(51), categories: ["c"], websites: ["w"])
        #expect(before.adding(Choice(apps: ["b"])) == Choice(apps: ["b"], categories: ["c"], websites: ["w"]))
        let websites = Choice(apps: ["a"], websites: many(51))
        #expect(websites.adding(Choice(websites: ["x"])) == Choice(apps: ["a"], websites: ["x"]))
    }
}

/// Whether the apps may have to be chosen again, because the permission was gone. Apple says that this voids the choice.
@Suite struct PermissionDoubtsTests {
    private var doubts = PermissionDoubts()

    /// As if iOS had ended the app in between.
    private func restarted(_ doubts: PermissionDoubts) throws -> PermissionDoubts {
        try JSONDecoder().decode(PermissionDoubts.self, from: JSONEncoder().encode(doubts))
    }

    @Test mutating func nothingToDoubtWithThePermission() {
        doubts.read(.given, hasApps: true)
        doubts.leave()
        doubts.read(.given, hasApps: true)
        #expect(!doubts.shouldChooseAgain)
    }

    @Test mutating func anOutrightNoIsEnough() {
        doubts.read(.withdrawn, hasApps: true)
        #expect(doubts.shouldChooseAgain)
    }

    /// iOS may only say "not determined", as if nobody had ever been asked.
    @Test mutating func goneAndBackAfterAVisitToTheSettings() {
        doubts.read(.missing, hasApps: true)
        #expect(!doubts.shouldChooseAgain)
        doubts.leave()
        doubts.read(.given, hasApps: true)
        #expect(doubts.shouldChooseAgain)
    }

    @Test mutating func goneAndBackAlthoughTheAppWasEnded() throws {
        doubts.read(.missing, hasApps: true)
        doubts = try restarted(doubts)
        doubts.read(.given, hasApps: true)
        #expect(doubts.shouldChooseAgain)
        #expect(try restarted(doubts).shouldChooseAgain)
    }

    /// Nobody can give it back in the settings without leaving Aufblick, so iOS was only late to say so.
    @Test mutating func aWrongReadingAtTheStartAsksForNothing() throws {
        doubts.read(.missing, hasApps: true)
        doubts.read(.missing, hasApps: true)
        doubts.read(.given, hasApps: true)
        #expect(!doubts.shouldChooseAgain)
        doubts = try restarted(doubts)
        doubts.read(.given, hasApps: true)
        #expect(!doubts.shouldChooseAgain)
    }

    @Test mutating func stillGoneOnTheNextVisitIsNoMistake() {
        doubts.read(.missing, hasApps: true)
        doubts.leave()
        doubts.read(.missing, hasApps: true)
        doubts.read(.given, hasApps: true)
        #expect(doubts.shouldChooseAgain)
    }

    @Test mutating func aWrongReadingAsksOnceAtMost() {
        doubts.read(.missing, hasApps: true)
        doubts.leave()
        doubts.read(.given, hasApps: true)
        doubts.choiceIsChecked()
        doubts.leave()
        doubts.read(.given, hasApps: true)
        #expect(!doubts.shouldChooseAgain)
    }

    /// Before the first unlock after a restart, the choice can't be read, and on the first start there is none.
    @Test mutating func withoutAppsNothingIsVoid() {
        for permission in [PermissionDoubts.Permission.missing, .withdrawn] {
            doubts.read(permission, hasApps: false)
            doubts.leave()
        }
        doubts.read(.given, hasApps: true)
        #expect(!doubts.shouldChooseAgain)
    }

    @Test mutating func givenBackInAufblick() {
        doubts.read(.missing, hasApps: true)
        doubts.permissionIsBack(hasApps: true)
        #expect(doubts.shouldChooseAgain)
        doubts.choiceIsChecked()
        #expect(!doubts.shouldChooseAgain)
        doubts.permissionIsBack(hasApps: false)
        #expect(!doubts.shouldChooseAgain)
    }

    /// iOS may start the app before the first unlock, when nothing stored can be read.
    @Test mutating func whatCouldNotBeReadAtTheStartStillCounts() {
        var stored = PermissionDoubts()
        stored.read(.withdrawn, hasApps: true)
        doubts.read(.given, hasApps: false)
        doubts.include(stored)
        doubts.read(.given, hasApps: true)
        #expect(doubts.shouldChooseAgain)
    }

    @Test mutating func aMissingPermissionThatCouldNotBeReadCountsToo() {
        var stored = PermissionDoubts()
        stored.read(.missing, hasApps: true)
        doubts.include(stored)
        doubts.read(.given, hasApps: true)
        #expect(doubts.shouldChooseAgain)
    }

    @Test mutating func aCheckedChoiceStaysChecked() {
        doubts.read(.withdrawn, hasApps: true)
        doubts.choiceIsChecked()
        doubts.include(doubts)
        doubts.read(.given, hasApps: true)
        #expect(!doubts.shouldChooseAgain)
    }
}
