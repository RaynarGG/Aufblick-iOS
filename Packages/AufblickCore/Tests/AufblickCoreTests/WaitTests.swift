import Foundation
import Testing
@testable import AufblickCore

private let berlin: Calendar = {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "Europe/Berlin")!
    return calendar
}()

private func at(_ hour: Int, _ minute: Int = 0, day: Int = 10) -> Date {
    berlin.date(from: DateComponents(year: 2027, month: 1, day: day, hour: hour, minute: minute))!
}

private func usedToday(_ used: Int, of budget: Int = 45) -> BlockingState {
    BlockingState(dailyBudgetMinutes: budget, budgetDay: DayKey(at(8), calendar: berlin), budgetUsedMinutes: used)
}

private struct IdleShield: AppShield {
    func openApps(from start: Date, until end: Date) {}
    func closeApps() {}
}

/// What the button shows while it fills.
@Suite struct WaitTests {
    private let start = ContinuousClock.now

    @Test(arguments: [(Wait.Way.session, 5), (.emergencyPass, 15)])
    func isOverAfterItsTimeAndNotAMomentEarlier(way: Wait.Way, seconds: Int) {
        let wait = Wait(for: way, from: start)
        #expect(wait.seconds(at: start) == seconds)
        #expect(!wait.isOver(at: start + .seconds(seconds) - .nanoseconds(1)))
        #expect(wait.isOver(at: start + .seconds(seconds)))
        #expect(wait.isOver(at: start + .seconds(3_600)))
    }

    /// The button fills a bit every second.
    @Test func fillsInEqualSteps() {
        let wait = Wait(for: .session, from: start)
        var now = start, seconds = [wait.seconds(at: start)], filled = [wait.share(at: start)]
        while let next = wait.nextChange(after: now, ideas: 0) {
            now = next
            seconds.append(wait.seconds(at: now))
            filled.append(wait.share(at: now))
        }
        #expect(seconds == [5, 4, 3, 2, 1, 0])
        #expect(filled == [0, 0.2, 0.4, 0.6, 0.8, 1])
        #expect(now == start + .seconds(5))
    }

    /// The 0 would promise a button that works.
    @Test func neverShowsZeroBeforeItIsOver() {
        let wait = Wait(for: .session, from: start)
        #expect(wait.seconds(at: start + .milliseconds(4_999)) == 1)
        #expect(wait.seconds(at: start + .seconds(5)) == 0)
        #expect(wait.seconds(at: start + .seconds(60)) == 0 && wait.share(at: start + .seconds(60)) == 1)
    }

    /// What the button shows, and for how long, for whoever looks at each change.
    private func turns(_ wait: Wait, of count: Int) -> [(turn: Int?, from: Double)] {
        var now = start, turns = [(wait.turn(at: now, of: count), 0.0)]
        while let next = wait.nextChange(after: now, ideas: count) {
            #expect(next > now)
            now = next
            let turn = wait.turn(at: now, of: count)
            if turn != turns.last?.0 { turns.append((turn, start.duration(to: now) / .seconds(1))) }
        }
        #expect(wait.isOver(at: now))
        return turns
    }

    /// Long enough to read each one and to picture it.
    @Test func everyIdeaHasTwoAndAHalfSeconds() {
        let session = turns(Wait(for: .session, from: start), of: 20)
        #expect(session.map(\.turn) == [0, 1, nil] && session.map(\.from) == [0, 2.5, 5])
        let pass = turns(Wait(for: .emergencyPass, from: start), of: 20)
        #expect(pass.map(\.turn) == [0, 1, 2, 3, 4, 5, nil] && pass.map(\.from) == [0, 2.5, 5, 7.5, 10, 12.5, 15])
    }

    /// Nothing is repeated. With few ideas, each one stays longer.
    @Test func fewIdeasShareTheTime() {
        #expect(turns(Wait(for: .emergencyPass, from: start), of: 2).map(\.from) == [0, 7.5, 15])
        #expect(turns(Wait(for: .emergencyPass, from: start), of: 1).map(\.turn) == [0, nil])
        for count in 1...40 {
            for length in 1...40 {
                let all = turns(Wait(for: .session, length: .seconds(length), from: start), of: count).compactMap(\.turn)
                #expect(all == Array(0..<all.count) && all.count <= count && !all.isEmpty, "\(count) in \(length) s")
            }
        }
    }

    @Test func withoutAnIdeaTheButtonStillFills() {
        let wait = Wait(for: .session, from: start)
        #expect(wait.turn(at: start, of: 0) == nil)
        #expect(wait.nextChange(after: start, ideas: 0) == start + .seconds(1))
    }

    /// UI tests shorten it like this.
    @Test func canHaveNoLengthAtAll() {
        let wait = Wait(for: .session, length: .zero, from: start)
        #expect(wait.isOver(at: start) && wait.seconds(at: start) == 0)
        #expect(wait.share(at: start) == 1 && wait.nextChange(after: start, ideas: 3) == nil)
        #expect(wait.turn(at: start, of: 3) == nil)
    }
}

/// The apps don't open before the moment to think is over, whatever the screen says.
@Suite struct WayInTests {
    private let start = ContinuousClock.now
    private let store: BlockingStateStore
    private let gatekeeper: Gatekeeper

    init() throws {
        let defaults = try #require(UserDefaults(suiteName: "wait.\(UUID().uuidString)"))
        store = BlockingStateStore(defaults: defaults)
        gatekeeper = Gatekeeper(
            store: store, reaches: ReachStore(defaults: defaults), shield: IdleShield(), calendar: berlin)
    }

    @Test func aSessionStartsOnlyAfterTheWait() throws {
        let wait = Wait(for: .session, from: start)
        #expect(throws: SessionError.tooEarly) {
            try gatekeeper.startSession(minutes: 5, after: wait, at: at(12), clock: start + .milliseconds(4_999))
        }
        #expect(store.load() == BlockingState())
        try gatekeeper.startSession(minutes: 5, after: wait, at: at(12), clock: start + .seconds(5))
        #expect(gatekeeper.status(at: at(12)) == .session(until: at(12, 5)))
    }

    @Test func thePassOpensOnlyAfterTheWait() throws {
        store.save(usedToday(45))
        let wait = Wait(for: .emergencyPass, from: start)
        #expect(throws: SessionError.tooEarly) {
            try gatekeeper.useEmergencyPass(after: wait, at: at(12), clock: start + .milliseconds(14_999))
        }
        #expect(store.load() == usedToday(45))
        try gatekeeper.useEmergencyPass(after: wait, at: at(12), clock: start + .seconds(15))
        #expect(gatekeeper.status(at: at(12)) == .emergency(until: at(12, 3)))
    }

    /// Setting the iPhone's clock forward doesn't make the moment shorter, and setting it back not longer.
    @Test func onlyTheClockThatNobodyCanSetCounts() throws {
        let wait = Wait(for: .session, from: start)
        #expect(throws: SessionError.tooEarly) {
            try gatekeeper.startSession(minutes: 5, after: wait, at: at(18), clock: start + .seconds(2))
        }
        try gatekeeper.startSession(minutes: 5, after: wait, at: at(6), clock: start + .seconds(5))
    }

    /// The shorter one would be a way around the longer one.
    @Test func eachWayHasItsOwnWait() {
        store.save(usedToday(45))
        #expect(throws: SessionError.tooEarly) {
            try gatekeeper.useEmergencyPass(
                after: Wait(for: .session, from: start), at: at(12), clock: start + .seconds(60))
        }
    }

    /// Waiting isn't a right to anything.
    @Test func theOtherRulesStillCount() {
        store.save(usedToday(30))
        #expect(throws: SessionError.exceedsBudget) {
            try gatekeeper.startSession(
                minutes: 30, after: Wait(for: .session, from: start), at: at(12), clock: start + .seconds(5))
        }
        #expect(throws: SessionError.notAllowedNow) {
            try gatekeeper.useEmergencyPass(
                after: Wait(for: .emergencyPass, from: start), at: at(12), clock: start + .seconds(15))
        }
    }

    /// The screen closes the question about the way in as soon as it leads nowhere.
    @Test func tellsWhetherTheWayIsStillThere() throws {
        func isOpen(_ way: Wait.Way, _ state: BlockingState, _ now: Date) -> Bool {
            SessionRules.isOpen(way, in: state, at: now, calendar: berlin)
        }
        let session = try SessionRules.start(minutes: 10, in: usedToday(0), at: at(12), calendar: berlin)
        #expect(isOpen(.session, usedToday(0), at(12)) && !isOpen(.emergencyPass, usedToday(0), at(12)))
        #expect(!isOpen(.session, session, at(12, 5)) && !isOpen(.emergencyPass, session, at(12, 5)))
        #expect(!isOpen(.session, session, at(12, 15)) && isOpen(.emergencyPass, session, at(12, 15)))
        // The break is over.
        #expect(isOpen(.session, session, at(12, 20)) && !isOpen(.emergencyPass, session, at(12, 20)))
        // The day is over.
        #expect(isOpen(.emergencyPass, usedToday(45), at(23, 59)))
        #expect(!isOpen(.emergencyPass, usedToday(45), at(0, day: 11)))
        let used = try SessionRules.useEmergencyPass(in: usedToday(45), at: at(12), calendar: berlin)
        #expect(!isOpen(.emergencyPass, used, at(12, 1)) && !isOpen(.emergencyPass, used, at(12, 10)))
    }
}

/// What the screens promise before someone starts.
@Suite struct AfterASessionTests {
    private func after(_ minutes: Int, _ state: BlockingState, at now: Date) -> BlockingStatus? {
        SessionRules.statusAfterSession(minutes: minutes, in: state, at: now, calendar: berlin)
    }

    @Test func aBreakFollows() {
        #expect(after(10, usedToday(15), at: at(14)) == .pause(until: at(14, 20)))
        #expect(after(15, usedToday(15), at: at(14)) == .pause(until: at(14, 30)))
    }

    /// 15 of 45 minutes are used, so 30 use up the rest.
    @Test func usingUpTheBudgetEndsTheDay() {
        #expect(after(30, usedToday(15), at: at(14)) == .limitReached(resetsAt: at(0, day: 11)))
        #expect(after(1, usedToday(44), at: at(14)) == .limitReached(resetsAt: at(0, day: 11)))
    }

    /// By the time it ends there's a new budget, so it's just a break.
    @Test func afterMidnightTheOldBudgetNoLongerCounts() {
        #expect(after(30, usedToday(15), at: at(23, 40)) == .pause(until: at(0, 40, day: 11)))
        #expect(after(30, usedToday(15), at: at(23, 30)) == .pause(until: at(0, 30, day: 11)))
        #expect(after(30, usedToday(15), at: at(23, 29)) == .limitReached(resetsAt: at(0, day: 11)))
    }

    @Test func nothingFollowsWhatCannotStart() throws {
        #expect(after(30, usedToday(20), at: at(14)) == nil)
        #expect(after(0, usedToday(20), at: at(14)) == nil)
        #expect(after(2, usedToday(45), at: at(14)) == nil)
        let session = try SessionRules.start(minutes: 10, in: usedToday(0), at: at(14), calendar: berlin)
        #expect(after(2, session, at: at(14, 5)) == nil)
    }
}
