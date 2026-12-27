import Foundation
import Testing
@testable import AufblickCore

private final class SpyShield: AppShield {
    struct Refused: Error {}
    var refuses = false
    private(set) var log: [String] = []

    func openApps(from start: Date, until end: Date) throws {
        if refuses { throw Refused() }
        log.append("open \(Int(end.timeIntervalSince(start)) / 60)")
    }

    func closeApps() { log.append("close") }
}

@Suite struct GatekeeperTests {
    private let shield = SpyShield()
    private let gatekeeper: Gatekeeper
    private let noon: Date
    private let calendar: Calendar

    init() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "Europe/Berlin"))
        self.calendar = calendar
        noon = try #require(calendar.date(from: DateComponents(year: 2027, month: 1, day: 10, hour: 12)))
        let name = "gatekeeper.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: name))
        gatekeeper = Gatekeeper(
            store: BlockingStateStore(defaults: defaults), reaches: ReachStore(defaults: defaults), shield: shield,
            calendar: calendar)
    }

    private func minutes(_ value: Double) -> Date { noon.addingTimeInterval(value * 60) }

    @Test func opensAndSaves() throws {
        try gatekeeper.startSession(minutes: 10, at: noon)
        #expect(shield.log == ["open 10"])
        #expect(gatekeeper.status(at: minutes(1)) == .session(until: minutes(10)))
    }

    @Test func aRefusedOpeningCostsNothing() {
        shield.refuses = true
        #expect(throws: SpyShield.Refused.self) { try gatekeeper.startSession(minutes: 10, at: noon) }
        #expect(gatekeeper.status(at: noon) == .ready(remainingMinutes: 45))
    }

    @Test func theShieldOffersTheLastLengthCappedByTheBudget() throws {
        #expect(gatekeeper.suggestedMinutes(at: noon) == 5)
        try gatekeeper.startSession(minutes: 30, at: noon)
        // 15 minutes are left once the break is over.
        #expect(gatekeeper.suggestedMinutes(at: minutes(60)) == 15)
    }

    @Test func closesWhenTheTimeIsUp() throws {
        try gatekeeper.startSession(minutes: 10, at: noon)
        gatekeeper.closeIfDue(at: minutes(5))
        #expect(shield.log == ["open 10"])
        gatekeeper.closeIfDue(at: minutes(10))
        #expect(shield.log == ["open 10", "close"])
    }

    @Test func closesAlthoughTheSystemCallsBackSlightlyEarly() throws {
        try gatekeeper.startSession(minutes: 10, at: noon)
        gatekeeper.closeAfterCallback(at: minutes(9))
        #expect(shield.log == ["open 10"])
        gatekeeper.closeAfterCallback(at: minutes(10).addingTimeInterval(-20))
        #expect(shield.log == ["open 10", "close"])
    }

    /// Whoever looks at Aufblick just before the end still sees the countdown, so the apps have to stay open too.
    @Test func lookingAtTheLastSecondsDoesNotTakeThemAway() throws {
        try gatekeeper.startSession(minutes: 10, at: noon)
        gatekeeper.closeIfDue(at: minutes(10).addingTimeInterval(-1))
        _ = gatekeeper.changeProtectedApps(
            from: ["a"], to: ["a", "b"], at: minutes(10).addingTimeInterval(-1), adding: { $0 + $1 }, save: { _ in })
        #expect(shield.log == ["open 10"])
    }

    @Test func aLateCallbackDoesNotCutTheNextSessionShort() throws {
        try gatekeeper.startSession(minutes: 2, at: noon)
        try gatekeeper.startSession(minutes: 15, at: minutes(5))
        // The stretched interval of the first session only ends now.
        gatekeeper.closeAfterCallback(at: minutes(16))
        #expect(shield.log == ["open 2", "open 15"])
    }
}
