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

private extension Gatekeeper {
    /// Changes nothing else.
    func changeBudget(to minutes: Int, confirmed: Bool = false, at now: Date) throws {
        try change(to: state.settings.with(budget: minutes), confirmed: confirmed, at: now)
    }
}

private extension BlockingSettings {
    func with(budget minutes: Int) -> Self {
        var settings = self
        settings.dailyBudgetMinutes = minutes
        return settings
    }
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

    /// It can't be taken back until tomorrow, so a slip must not be enough.
    @Test(arguments: [15, 30]) func aBudgetThatEndsTheDayNeedsAYes(minutes: Int) {
        store.save(usedToday(30))
        #expect(throws: SessionError.needsConfirmation) { try gatekeeper.changeBudget(to: minutes, at: at(12)) }
        #expect(store.load() == usedToday(30))
    }

    /// Saying yes only answers that one question.
    @Test func aYesIsNoWayAroundAnything() throws {
        store.save(usedToday(45))
        #expect(throws: SessionError.notAllowedNow) { try gatekeeper.changeBudget(to: 60, confirmed: true, at: at(12)) }
        #expect(throws: SessionError.budgetNotOffered) { try gatekeeper.changeBudget(to: 10, confirmed: true, at: at(12)) }
        store.save(usedToday(15))
        try gatekeeper.startSession(minutes: 10, at: at(12))
        #expect(throws: SessionError.notAllowedNow) { try gatekeeper.changeBudget(to: 15, confirmed: true, at: at(12, 5)) }
    }

    /// Someone who hesitates past midnight has a new day, and nothing ends.
    @Test func aYesAfterMidnightJustChangesTheBudget() throws {
        store.save(usedToday(30))
        try gatekeeper.changeBudget(to: 15, confirmed: true, at: at(0, 1, day: 11))
        #expect(gatekeeper.status(at: at(0, 1, day: 11)) == .ready(remainingMinutes: 15))
    }

    @Test(arguments: [15, 30]) func aBudgetThatIsUsedAlreadyEndsTheDay(minutes: Int) throws {
        store.save(usedToday(30))
        try gatekeeper.changeBudget(to: minutes, confirmed: true, at: at(12))
        #expect(gatekeeper.status(at: at(12)) == .limitReached(resetsAt: at(0, day: 11)))
        #expect(throws: SessionError.notAllowedNow) { try gatekeeper.changeBudget(to: 45, at: at(18)) }
        #expect(gatekeeper.status(at: at(0, day: 11)) == .ready(remainingMinutes: minutes))
    }

    /// The settings say so before it happens.
    @Test func tellsBeforehandWhetherABudgetEndsTheDay() {
        let state = usedToday(30)
        #expect(state.wouldBeSpent(with: state.settings.with(budget: 15), at: at(12), calendar: berlin))
        #expect(state.wouldBeSpent(with: state.settings.with(budget: 30), at: at(12), calendar: berlin))
        #expect(!state.wouldBeSpent(with: state.settings.with(budget: 35), at: at(12), calendar: berlin))
        #expect(!state.wouldBeSpent(with: state.settings.with(budget: 15), at: at(0, day: 11), calendar: berlin))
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

    /// Whatever happened, also on a day when the clocks change: the settings are open exactly while a session could
    /// start, and what they say about it is true.
    @Test(arguments: ["Europe/Berlin", "America/Santiago", "Africa/Cairo", "Australia/Lord_Howe", "America/Havana"])
    func alwaysTellsTheTruth(zone: String) throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: zone))
        let clocksChange = try #require(calendar.timeZone.nextDaylightSavingTimeTransition(after: at(12)))
        func lock(_ state: BlockingState, _ now: Date) -> SettingsLock? {
            BlockingPolicy.settingsLock(of: state, at: now, calendar: calendar)
        }

        for round in 0..<100 {
            var state = BlockingState(dailyBudgetMinutes: [15, 20, 45].randomElement()!)
            var now = round.isMultiple(of: 2) ? at(22) : clocksChange.addingTimeInterval(-2 * 3_600)
            for _ in 0..<8 {
                now += Double.random(in: 0...1_200)
                if let next = try? SessionRules.start(minutes: [2, 5, 10, 30].randomElement()!, in: state, at: now, calendar: calendar) {
                    state = next
                } else if let next = try? SessionRules.useEmergencyPass(in: state, at: now, calendar: calendar) {
                    state = next
                }
                now += Double.random(in: 0...900)

                let status = BlockingPolicy.status(of: state, at: now, calendar: calendar)
                switch lock(state, now) {
                case nil:
                    #expect(status == .ready(remainingMinutes: state.remainingMinutes(at: now, calendar: calendar)))
                    for minutes in [15, 20, 45] {
                        let changed = try SessionRules.change(
                            to: state.settings.with(budget: minutes), confirmed: true, in: state, at: now, calendar: calendar)
                        let ends = state.wouldBeSpent(with: state.settings.with(budget: minutes), at: now, calendar: calendar)
                        #expect((changed.remainingMinutes(at: now, calendar: calendar) == 0) == ends)
                    }
                case .untilBreakEnds(let end):
                    #expect(status.changesAt != nil, "\(state) at \(now)")
                    // Not a second earlier.
                    #expect(lock(state, end) == nil && lock(state, end.addingTimeInterval(-1)) != nil)
                case .untilTomorrow:
                    #expect(status.changesAt != nil, "\(state) at \(now)")
                    let midnight = BlockingPolicy.nextMidnight(after: now, calendar: calendar)
                    #expect(lock(state, midnight.addingTimeInterval(-1)) != nil)
                    // A break may still reach into the next day.
                    #expect(lock(state, midnight.addingTimeInterval(3_600)) == nil)
                }
            }
        }
    }
}

/// Taking an app off the list opens it right away, so it would be a way around a break or a spent budget.
@Suite struct ProtectedAppsTests {
    private final class SpyShield: AppShield {
        var whenClosing: () -> Void = {}
        func openApps(from start: Date, until end: Date) {}
        func closeApps() { whenClosing() }
    }

    private let shield = SpyShield()
    private let store: BlockingStateStore
    private let gatekeeper: Gatekeeper

    init() throws {
        let defaults = try #require(UserDefaults(suiteName: "apps.\(UUID().uuidString)"))
        store = BlockingStateStore(defaults: defaults)
        gatekeeper = Gatekeeper(
            store: store, reaches: ReachStore(defaults: defaults), shield: shield, calendar: berlin)
    }

    /// Returns what counts afterwards, and checks that exactly this was saved.
    private func change(_ saved: Choice, to chosen: Choice, at now: Date) throws -> Choice {
        var stored = saved
        let result = try gatekeeper.changeProtectedApps(from: saved, to: chosen, at: now) { stored = $0 }
        #expect(result == stored)
        return result
    }

    @Test func canChangeWhileASessionCouldStart() throws {
        #expect(try change(["a", "b"], to: ["b", "c"], at: at(12)) == ["b", "c"])
        #expect(try change(["a"], to: [], at: at(12)) == [])
    }

    /// The picker may have been open since before the session started, so only the moment of saving counts.
    @Test func nothingComesOffTheListDuringASessionAndItsBreak() throws {
        try gatekeeper.startSession(minutes: 10, at: at(12))
        #expect(try change(["a", "b"], to: ["b"], at: at(12, 5)) == ["a", "b"])
        #expect(try change(["a", "b"], to: [], at: at(12, 15)) == ["a", "b"])
        #expect(try change(["a", "b"], to: ["b"], at: at(12, 20)) == ["b"])
    }

    @Test func nothingComesOffTheListWhileTheBudgetIsSpentOrThePassRuns() throws {
        store.save(usedToday(45))
        #expect(try change(["a"], to: [], at: at(12)) == ["a"])
        try gatekeeper.useEmergencyPass(at: at(12))
        #expect(try change(["a"], to: [], at: at(12, 1)) == ["a"])
        #expect(try change(["a"], to: [], at: at(0, day: 11)) == [])
    }

    /// More protection is never a way around anything. Whoever has none at all always finds the way back.
    @Test func moreAppsAreAlwaysWelcome() throws {
        store.save(usedToday(45))
        #expect(try change(["a"], to: ["b"], at: at(12)) == ["a", "b"])
        #expect(try change([], to: ["a", "b"], at: at(12)) == ["a", "b"])
    }

    // MARK: More than iOS can close

    private func names(_ count: Int, _ name: String) -> Set<String> { Set((0..<count).map { "\(name)\($0)" }) }

    /// Expects that nothing was saved and the old choice stays closed.
    private func expectRefused(_ why: TooManyApps, _ saved: Choice, _ chosen: Choice, at now: Date, line: Int = #line) {
        let place = SourceLocation(fileID: #fileID, filePath: #filePath, line: line, column: 1)
        var closings = 0
        shield.whenClosing = { closings += 1 }
        #expect(throws: why, sourceLocation: place) {
            try gatekeeper.changeProtectedApps(from: saved, to: chosen, at: now) { _ in
                Issue.record("Saved", sourceLocation: place)
            }
        }
        #expect(closings == 1, sourceLocation: place)
    }

    @Test func aChoiceThatDoesNotFitIsNotSaved() throws {
        #expect(try change(["a"], to: Choice(apps: names(50, "b")), at: at(12)).count == 50)
        expectRefused(.chosen, ["a"], Choice(apps: names(51, "b")), at: at(12))
        expectRefused(.chosen, ["a"], Choice(websites: names(51, "b")), at: at(12))
    }

    @Test func theEarlierAppsCountDuringABreak() throws {
        store.save(usedToday(45))
        let earlier = Choice(apps: names(30, "a"), websites: names(30, "w"))
        #expect(try change(earlier, to: Choice(apps: names(20, "b"), websites: names(20, "x")), at: at(12)).count == 100)
        expectRefused(.withEarlierOnes, earlier, Choice(apps: names(21, "b")), at: at(12))
        expectRefused(.withEarlierOnes, earlier, Choice(websites: names(21, "x")), at: at(12))
        // Fewer wouldn't help here, because this doesn't even fit alone.
        expectRefused(.chosen, earlier, Choice(apps: names(51, "b")), at: at(12))
        // Those that are chosen again need no room of their own.
        #expect(try change(earlier, to: Choice(apps: names(50, "a")), at: at(12)).count == 80)
    }

    /// Someone whose old apps are possibly void always finds a way on: categories fit during the break, everything after it.
    @Test func theLimitIsNoDeadEnd() throws {
        try gatekeeper.startSession(minutes: 10, at: at(12))
        let earlier = Choice(apps: names(50, "a")), games = Choice(categories: ["games"])
        expectRefused(.withEarlierOnes, earlier, ["b"], at: at(12, 15))
        #expect(try change(earlier, to: games, at: at(12, 15)) == earlier.adding(games))
        #expect(try change(earlier, to: ["b"], at: at(12, 20)) == ["b"])
    }

    /// Stored by a version that didn't count yet. Whatever is chosen would be refused together with it.
    @Test func aListThatNeverFitIsReplacedEvenDuringABreak() throws {
        store.save(usedToday(45))
        let earlier = Choice(apps: names(60, "a"), categories: ["games"])
        #expect(try change(earlier, to: ["b"], at: at(12)) == Choice(apps: ["b"], categories: ["games"]))
        expectRefused(.chosen, earlier, earlier, at: at(12))
    }

    @Test func theShieldFollowsWhatWasSaved() throws {
        var saved: Choice = ["a"], closed: [Choice] = []
        shield.whenClosing = { closed.append(saved) }
        _ = try gatekeeper.changeProtectedApps(from: saved, to: ["b"], at: at(12)) { saved = $0 }
        #expect(closed == [["b"]])
    }

    @Test func openAppsStayOpen() throws {
        try gatekeeper.startSession(minutes: 10, at: at(12))
        shield.whenClosing = { Issue.record("Closed during a session") }
        _ = try change(["a"], to: ["a", "b"], at: at(12, 5))
    }
}
