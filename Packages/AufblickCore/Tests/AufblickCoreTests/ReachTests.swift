import Foundation
import Testing
@testable import AufblickCore

private final class FakeShield: AppShield {
    struct Refused: Error {}
    var refuses = false

    func openApps(from start: Date, until end: Date) throws {
        if refuses { throw Refused() }
    }

    func closeApps() {}
}

@Suite struct ReachTests {
    private let shield = FakeShield()
    private let gatekeeper: Gatekeeper
    private let reaches: ReachStore
    private let defaults: UserDefaults
    private let noon = Date(timeIntervalSinceReferenceDate: 820_000_000)

    init() throws {
        defaults = try #require(UserDefaults(suiteName: "reach.\(UUID().uuidString)"))
        reaches = ReachStore(defaults: defaults)
        gatekeeper = Gatekeeper(
            store: BlockingStateStore(defaults: defaults), reaches: reaches, shield: shield,
            calendar: Calendar(identifier: .gregorian))
    }

    private func minutes(_ value: Double) -> Date { noon.addingTimeInterval(value * 60) }

    private func reach(_ token: String = "a", _ kind: Reach.Kind = .app, at date: Date? = nil) -> Reach {
        Reach(kind: kind, token: Data(token.utf8), at: date ?? noon)
    }

    // MARK: How long it counts

    @Test(arguments: [Reach.Kind.app, .website, .category]) func isKnownRightAfterwards(kind: Reach.Kind) {
        gatekeeper.remember(reach("token", kind))
        #expect(gatekeeper.reach(at: minutes(0.1)) == reach("token", kind))
    }

    @Test func countsForFiveMinutes() {
        #expect(reach().endsAt == minutes(5))
        #expect(reach().counts(at: noon))
        #expect(reach().counts(at: minutes(4.99)))
        #expect(!reach().counts(at: minutes(5)))
    }

    @Test func nobodyReachedForAnything() {
        #expect(gatekeeper.reach(at: noon) == nil)
    }

    @Test func theLatestOneCounts() {
        gatekeeper.remember(reach("a"))
        gatekeeper.remember(reach("b", .website, at: minutes(4)))
        #expect(gatekeeper.reach(at: minutes(6)) == reach("b", .website, at: minutes(4)))
    }

    /// Showing the one before would name the wrong app.
    @Test func anUnreadableTokenReplacesTheOneBefore() {
        gatekeeper.remember(reach())
        gatekeeper.remember(nil)
        #expect(gatekeeper.reach(at: noon) == nil)
    }

    // MARK: Changed clocks

    @Test func aClockSetBackEndsIt() {
        #expect(!reach().counts(at: minutes(-2)))
        #expect(!reach().counts(at: minutes(-60)))
    }

    @Test func aFewSecondsOfClockCorrectionChangeNothing() {
        #expect(reach().counts(at: minutes(-0.5)))
    }

    /// Otherwise it would come back out of nowhere once the clock gets there again.
    @Test func whatNoLongerCountsIsForgotten() {
        for wrongTime in [minutes(-60), minutes(5)] {
            gatekeeper.remember(reach())
            #expect(gatekeeper.reach(at: wrongTime) == nil)
            #expect(reaches.load() == nil)
            #expect(gatekeeper.reach(at: noon) == nil)
        }
    }

    // MARK: What ends it

    /// The shortest session and its break only take four minutes.
    @Test func aSessionEndsIt() throws {
        gatekeeper.remember(reach())
        try gatekeeper.startSession(minutes: 2, at: minutes(0.5))
        #expect(gatekeeper.status(at: minutes(4.6)) == .ready(remainingMinutes: 43))
        #expect(gatekeeper.reach(at: minutes(4.6)) == nil)
    }

    @Test func theEmergencyPassEndsIt() throws {
        try gatekeeper.startSession(minutes: 2, at: minutes(-2))
        gatekeeper.remember(reach())
        try gatekeeper.useEmergencyPass(at: minutes(0.5))
        #expect(gatekeeper.reach(at: minutes(1)) == nil)
    }

    /// The user can try again, and still for the same app.
    @Test func aRefusedOpeningDoesNotEndIt() {
        gatekeeper.remember(reach())
        shield.refuses = true
        #expect(throws: FakeShield.Refused.self) { try gatekeeper.startSession(minutes: 2, at: minutes(1)) }
        #expect(gatekeeper.reach(at: minutes(1)) == reach())
    }

    /// iOS can take a moment to lift the shield. Whoever taps it then already has their session.
    @Test func whileTheAppsAreOpenNobodyHasToReach() throws {
        try gatekeeper.startSession(minutes: 2, at: noon)
        gatekeeper.remember(reach(at: minutes(1)))
        #expect(gatekeeper.reach(at: minutes(1)) == nil)
    }

    @Test func aBreakThatEndsInTimeKeepsIt() throws {
        try gatekeeper.startSession(minutes: 2, at: noon)
        gatekeeper.remember(reach(at: minutes(3)))
        #expect(gatekeeper.status(at: minutes(3)) == .pause(until: minutes(4)))
        #expect(gatekeeper.reach(at: minutes(5)) == reach(at: minutes(3)))
    }

    /// Tokens can't be compared: the shield sometimes gets another one than the picker, and a category hides
    /// which app it was. So every change of the protected apps ends it.
    @Test func changingTheProtectedAppsEndsIt() {
        gatekeeper.remember(reach())
        gatekeeper.protectedAppsChanged()
        #expect(gatekeeper.reach(at: noon) == nil)
    }

    // MARK: Storage

    @Test func aBrokenEntryIsNoReach() {
        reaches.save(reach())
        for broken in ["", "null", "{}", #"{"kind":"planet","token":"YQ==","at":0}"#] {
            defaults.set(Data(broken.utf8), forKey: ReachStore.key)
            #expect(gatekeeper.reach(at: noon) == nil, "\(broken)")
        }
    }

    /// The shield saves it while the app may be saving something else.
    @Test func neitherTouchesWhatTheOtherStores() throws {
        let before = try gatekeeper.startSession(minutes: 2, at: minutes(-5))
        gatekeeper.remember(reach())
        #expect(gatekeeper.state == before)
        #expect(TodayStore(defaults: defaults).load() == TodayState())
    }
}
