import Foundation
import Testing
@testable import AufblickCore

/// What someone can change in the settings, and when. Neither may turn into a way around a break or a spent budget.
private let berlin: Calendar = {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "Europe/Berlin")!
    return calendar
}()

private func at(_ hour: Int, _ minute: Int = 0, day: Int = 10) -> Date {
    berlin.date(from: DateComponents(year: 2027, month: 1, day: day, hour: hour, minute: minute))!
}

private struct IdleShield: AppShield {
    func openApps(from start: Date, until end: Date) {}
    func closeApps() {}
}

private func usedToday(_ used: Int, of budget: Int = 45) -> BlockingState {
    BlockingState(dailyBudgetMinutes: budget, budgetDay: DayKey(at(8), calendar: berlin), budgetUsedMinutes: used)
}

private func status(_ state: BlockingState, _ now: Date) -> BlockingStatus {
    BlockingPolicy.status(of: state, at: now, calendar: berlin)
}

private func lock(_ state: BlockingState, _ now: Date) -> SettingsLock? {
    BlockingPolicy.settingsLock(of: state, at: now, calendar: berlin)
}

@Suite struct DailyBudgetTests {
    private let defaults: UserDefaults
    private let store: BlockingStateStore
    private let gatekeeper: Gatekeeper

    init() throws {
        defaults = try #require(UserDefaults(suiteName: "settings.\(UUID().uuidString)"))
        store = BlockingStateStore(defaults: defaults)
        gatekeeper = Gatekeeper(
            store: store, reaches: ReachStore(defaults: defaults), shield: IdleShield(), calendar: berlin)
    }

    @Test func aNewBudgetCountsRightAway() throws {
        store.save(usedToday(15))
        try gatekeeper.changeBudget(to: 60, at: at(12))
        #expect(gatekeeper.status(at: at(12)) == .ready(remainingMinutes: 45))
        try gatekeeper.changeBudget(to: 20, at: at(12))
        #expect(gatekeeper.status(at: at(12)) == .ready(remainingMinutes: 5))
    }

    @Test func onlyTheBudgetChanges() throws {
        var state = try SessionRules.start(minutes: 10, in: usedToday(5), at: at(9), calendar: berlin)
        store.save(state)
        try gatekeeper.changeBudget(to: 90, at: at(12))
        state.dailyBudgetMinutes = 90
        #expect(store.load() == state)
    }

    @Test(arguments: [15, 45, 180]) func offersTheWholeRange(minutes: Int) throws {
        try gatekeeper.changeBudget(to: minutes, at: at(12))
        #expect(store.load().dailyBudgetMinutes == minutes)
    }

    @Test(arguments: [-5, 0, 10, 17, 185, 1_440]) func refusesWhatIsNotOffered(minutes: Int) {
        #expect(throws: SessionError.budgetNotOffered) { try gatekeeper.changeBudget(to: minutes, at: at(12)) }
        #expect(store.load().dailyBudgetMinutes == 45)
    }

    // MARK: Not a way around anything

    @Test(arguments: [15, 180]) func staysAsItIsWhileTheBudgetIsSpent(minutes: Int) {
        store.save(usedToday(45))
        #expect(throws: SessionError.notAllowedNow) { try gatekeeper.changeBudget(to: minutes, at: at(12)) }
        #expect(gatekeeper.status(at: at(12)) == .limitReached(resetsAt: at(0, day: 11)))
    }

    /// The last session of the day runs although the budget is spent. Raising it then would skip the limit.
    @Test func staysAsItIsDuringASessionAndItsBreak() throws {
        store.save(usedToday(35))
        try gatekeeper.startSession(minutes: 10, at: at(12))
        for now in [at(12, 5), at(12, 15)] {
            #expect(throws: SessionError.notAllowedNow) { try gatekeeper.changeBudget(to: 180, at: now) }
        }
        #expect(gatekeeper.status(at: at(12, 30)) == .limitReached(resetsAt: at(0, day: 11)))
    }

    @Test(arguments: [30, 45]) func staysAsItIsWhileTheEmergencyPassRuns(used: Int) throws {
        // Out of a break or out of a spent budget.
        store.save(usedToday(used - 15))
        try gatekeeper.startSession(minutes: 15, at: at(12))
        try gatekeeper.useEmergencyPass(at: at(12, 20))
        #expect(throws: SessionError.notAllowedNow) { try gatekeeper.changeBudget(to: 180, at: at(12, 21)) }
    }

    /// The shield starts sessions too, on versions of iOS where it can't open Aufblick.
    @Test func aSessionThatStartedElsewhereCounts() throws {
        let shield = Gatekeeper(
            store: store, reaches: ReachStore(defaults: defaults), shield: IdleShield(), calendar: berlin)
        #expect(gatekeeper.status(at: at(12)) == .ready(remainingMinutes: 45))
        try shield.startSession(minutes: 5, at: at(12))
        #expect(throws: SessionError.notAllowedNow) { try gatekeeper.changeBudget(to: 180, at: at(12, 1)) }
        #expect(store.load().budgetUsedMinutes == 5)
    }

    // MARK: Less than what is used already

    @Test(arguments: [15, 30]) func aBudgetThatIsUsedAlreadyEndsTheDay(minutes: Int) throws {
        store.save(usedToday(30))
        try gatekeeper.changeBudget(to: minutes, at: at(12))
        #expect(gatekeeper.status(at: at(12)) == .limitReached(resetsAt: at(0, day: 11)))
        #expect(throws: SessionError.notAllowedNow) { try gatekeeper.changeBudget(to: 45, at: at(18)) }
        #expect(gatekeeper.status(at: at(0, day: 11)) == .ready(remainingMinutes: minutes))
    }

    /// The settings say so before it happens.
    @Test func tellsBeforehandWhetherABudgetEndsTheDay() {
        let state = usedToday(30)
        #expect(state.wouldBeSpent(withBudget: 15, at: at(12), calendar: berlin))
        #expect(state.wouldBeSpent(withBudget: 30, at: at(12), calendar: berlin))
        #expect(!state.wouldBeSpent(withBudget: 35, at: at(12), calendar: berlin))
        #expect(!state.wouldBeSpent(withBudget: 15, at: at(0, day: 11), calendar: berlin))
    }

    // MARK: Midnight

    @Test func canChangeAgainFromMidnight() throws {
        store.save(usedToday(45))
        #expect(throws: SessionError.notAllowedNow) { try gatekeeper.changeBudget(to: 60, at: at(23, 59)) }
        try gatekeeper.changeBudget(to: 60, at: at(0, day: 11))
        #expect(gatekeeper.status(at: at(0, day: 11)) == .ready(remainingMinutes: 60))
    }

    @Test func aBreakAcrossMidnightStillCounts() throws {
        try gatekeeper.startSession(minutes: 30, at: at(23, 40))
        #expect(throws: SessionError.notAllowedNow) { try gatekeeper.changeBudget(to: 60, at: at(0, 20, day: 11)) }
        try gatekeeper.changeBudget(to: 60, at: at(0, 40, day: 11))
    }
}

@Suite struct SettingsLockTests {
    @Test func isOpenWheneverASessionCouldStart() throws {
        #expect(lock(BlockingState(), at(12)) == nil)
        #expect(lock(usedToday(44), at(12)) == nil)
        let state = try SessionRules.start(minutes: 10, in: usedToday(0), at: at(12), calendar: berlin)
        #expect(lock(state, at(12, 20)) == nil)
    }

    /// A session can't be over without its break, so both count.
    @Test func lastsUntilTheBreakIsOver() throws {
        let state = try SessionRules.start(minutes: 10, in: usedToday(0), at: at(12), calendar: berlin)
        #expect(lock(state, at(12, 5)) == .untilBreakEnds(at(12, 20)))
        #expect(lock(state, at(12, 15)) == .untilBreakEnds(at(12, 20)))
    }

    @Test func lastsUntilTomorrowWhenTheBudgetIsSpent() throws {
        #expect(lock(usedToday(45), at(12)) == .untilTomorrow)
        // Already known while the last session runs.
        let state = try SessionRules.start(minutes: 10, in: usedToday(35), at: at(12), calendar: berlin)
        #expect(lock(state, at(12, 5)) == .untilTomorrow)
    }

    @Test func thePassEndsNothing() throws {
        var state = try SessionRules.start(minutes: 10, in: usedToday(0), at: at(12), calendar: berlin)
        state = try SessionRules.useEmergencyPass(in: state, at: at(12, 12), calendar: berlin)
        #expect(lock(state, at(12, 13)) == .untilBreakEnds(at(12, 20)))
        let spent = try SessionRules.useEmergencyPass(in: usedToday(45), at: at(12), calendar: berlin)
        #expect(lock(spent, at(12, 1)) == .untilTomorrow)
    }

    /// The pass runs longer than the break here.
    @Test func aPassCanOutlastTheBreak() throws {
        var state = try SessionRules.start(minutes: 10, in: usedToday(0), at: at(12), calendar: berlin)
        state = try SessionRules.useEmergencyPass(in: state, at: at(12, 19), calendar: berlin)
        #expect(lock(state, at(12, 21)) == .untilBreakEnds(at(12, 22)))
        #expect(lock(state, at(12, 22)) == nil)
    }

    @Test func followsABreakPastMidnight() throws {
        let state = try SessionRules.start(minutes: 30, in: usedToday(15), at: at(23, 40), calendar: berlin)
        // The session used up the budget, but by the time it ends there's a new one.
        #expect(lock(state, at(23, 50)) == .untilBreakEnds(at(0, 40, day: 11)))
    }

    /// Whatever happened, the lock says exactly whether the budget can change.
    @Test func agreesWithTheRuleForTheBudget() throws {
        var generator = SystemRandomNumberGenerator()
        for _ in 0..<300 {
            var state = usedToday(Int.random(in: 0...45, using: &generator))
            var now = at(23)
            for _ in 0..<6 {
                now += Double.random(in: 0...1_200, using: &generator)
                if let next = try? SessionRules.start(minutes: [2, 5, 10].randomElement()!, in: state, at: now, calendar: berlin) {
                    state = next
                } else if let next = try? SessionRules.useEmergencyPass(in: state, at: now, calendar: berlin) {
                    state = next
                }
                now += Double.random(in: 0...600, using: &generator)
                let changed = try? SessionRules.changeBudget(to: 60, in: state, at: now, calendar: berlin)
                #expect((changed == nil) == (lock(state, now) != nil), "\(state) at \(now)")
                // What it promises is true: at that moment nothing stands in the way, and not a second earlier.
                if case .untilBreakEnds(let end) = lock(state, now) {
                    #expect(lock(state, end) == nil)
                    #expect(lock(state, end.addingTimeInterval(-1)) != nil)
                }
            }
        }
    }
}

/// Moments at which an open screen has to look again.
@Suite struct StatusChangeTests {
    private func changes(_ state: BlockingState, after now: Date) -> [Date] {
        BlockingPolicy.statusChanges(of: state, after: now, calendar: berlin)
    }

    /// Nobody does anything, but what was used yesterday doesn't count any more.
    @Test func aNewDayCountsAlthoughNothingRuns() {
        #expect(changes(usedToday(15), after: at(12)) == [at(0, day: 11)])
        #expect(changes(usedToday(45), after: at(12)) == [at(0, day: 11)])
    }

    @Test func sessionBreakAndMidnightFollowEachOther() throws {
        let state = try SessionRules.start(minutes: 10, in: usedToday(0), at: at(12), calendar: berlin)
        #expect(changes(state, after: at(12, 1)) == [at(12, 10), at(12, 20), at(0, day: 11)])
    }

    @Test func aBreakCanEndAfterMidnight() throws {
        let state = try SessionRules.start(minutes: 30, in: BlockingState(), at: at(23, 40), calendar: berlin)
        #expect(changes(state, after: at(23, 50)) == [at(0, day: 11), at(0, 10, day: 11), at(0, 40, day: 11)])
    }

    /// A budget of zero can't be chosen, but damaged data could contain it. Then every midnight ends in the same limit.
    @Test(.timeLimit(.minutes(1))) func endsEvenIfTheLimitNeverDoes() {
        #expect(changes(BlockingState(dailyBudgetMinutes: 0), after: at(12)).first == at(0, day: 11))
    }
}
