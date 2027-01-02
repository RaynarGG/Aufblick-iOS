import Foundation
import Testing
@testable import AufblickCore

/// The second method: after a moment to think the apps open, and after a while the next reminder comes. Nothing is ever closed for
/// good, but the apps never open without an end either.
private let berlin: Calendar = {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "Europe/Berlin")!
    return calendar
}()

private func at(_ hour: Int, _ minute: Int = 0, _ second: Int = 0, day: Int = 10) -> Date {
    berlin.date(from: DateComponents(year: 2027, month: 1, day: day, hour: hour, minute: minute, second: second))!
}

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

private func reminders(_ minutes: Int = 10, used: Int = 0) -> BlockingState {
    BlockingState(
        method: .reminders, reminderMinutes: minutes, budgetDay: DayKey(at(8), calendar: berlin), budgetUsedMinutes: used)
}

private extension BlockingSettings {
    func with(_ method: BlockingMethod, every minutes: Int = 10, budget: Int = 45) -> Self {
        BlockingSettings(method: method, reminderMinutes: minutes, dailyBudgetMinutes: budget)
    }
}

@Suite struct ReminderTests {
    private let shield = SpyShield()
    private let store: BlockingStateStore
    private let gatekeeper: Gatekeeper

    init() throws {
        let defaults = try #require(UserDefaults(suiteName: "reminders.\(UUID().uuidString)"))
        store = BlockingStateStore(defaults: defaults)
        gatekeeper = Gatekeeper(store: store, reaches: ReachStore(defaults: defaults), shield: shield, calendar: berlin)
    }

    private func change(to method: BlockingMethod, every minutes: Int = 10, confirmed: Bool = false, at now: Date) throws {
        let settings = BlockingSettings(method: method, reminderMinutes: minutes, dailyBudgetMinutes: store.load().dailyBudgetMinutes)
        try gatekeeper.change(to: settings, confirmed: confirmed, at: now)
    }

    // MARK: Going on

    @Test(arguments: [5, 10, 15, 30]) func opensUntilTheNextReminder(minutes: Int) throws {
        store.save(reminders(minutes))
        #expect(gatekeeper.status(at: at(12)) == .reminder)
        try gatekeeper.goOn(at: at(12))
        #expect(shield.log == ["open \(minutes)"])
        #expect(gatekeeper.status(at: at(12)) == .untilReminder(at(12, minutes)))
        #expect(gatekeeper.status(at: at(12, minutes)) == .reminder)
    }

    /// All day long, without a break, a budget or a pass.
    @Test func asOftenAsSomeoneLikes() throws {
        store.save(reminders(30, used: 45))
        var now = at(0)
        while now < at(23) {
            try gatekeeper.goOn(at: now)
            now += 1_800
            #expect(gatekeeper.status(at: now) == .reminder)
        }
        #expect(store.load().budgetUsedMinutes == 45 && store.load().emergencyPassDay == nil)
    }

    @Test func notWhileTheAppsAreOpen() throws {
        store.save(reminders())
        try gatekeeper.goOn(at: at(12))
        #expect(throws: SessionError.notAllowedNow) { try gatekeeper.goOn(at: at(12, 5)) }
        #expect(gatekeeper.status(at: at(12, 5)) == .untilReminder(at(12, 10)))
    }

    @Test func eachMethodOnlyHasItsOwnWayIn() {
        store.save(reminders(used: 45))
        #expect(throws: SessionError.self) { try gatekeeper.startSession(minutes: 5, at: at(12)) }
        #expect(throws: SessionError.self) { try gatekeeper.useEmergencyPass(at: at(12)) }
        #expect(SessionRules.statusAfterSession(minutes: 5, in: store.load(), at: at(12), calendar: berlin) == nil)
        store.save(BlockingState())
        #expect(throws: SessionError.notAllowedNow) { try gatekeeper.goOn(at: at(12)) }

        for (state, open) in [(reminders(used: 45), Wait.Way.reminder), (BlockingState(), .session)] {
            for way in [Wait.Way.session, .reminder, .emergencyPass] {
                #expect(SessionRules.isOpen(way, in: state, at: at(12), calendar: berlin) == (way == open))
            }
        }
    }

    @Test func aMomentToThinkComesFirst() throws {
        store.save(reminders())
        let start = ContinuousClock.now, wait = Wait(for: .reminder, from: start)
        #expect(throws: SessionError.tooEarly) {
            try gatekeeper.goOn(after: wait, at: at(12), clock: start + .seconds(4.9))
        }
        #expect(throws: SessionError.tooEarly) {
            try gatekeeper.goOn(after: Wait(for: .session, from: start), at: at(12), clock: start + .seconds(60))
        }
        try gatekeeper.goOn(after: wait, at: at(12), clock: start + .seconds(5))
        #expect(shield.log == ["open 10"])
    }

    @Test func aRefusedOpeningLeavesEverythingAsItWas() {
        store.save(reminders())
        shield.refuses = true
        #expect(throws: SpyShield.Refused.self) { try gatekeeper.goOn(at: at(12)) }
        #expect(store.load() == reminders() && shield.log == ["close"])
    }

    // MARK: The next reminder

    /// Screen Time may call back a little early. The apps are closed then, so nobody may have to wait for the exact end.
    @Test func whoeverSeesTheReminderCanGoOnRightAway() throws {
        store.save(reminders())
        try gatekeeper.goOn(at: at(12))
        gatekeeper.closeAfterCallback(at: at(12, 9, 20))
        #expect(shield.log == ["open 10"])
        #expect(gatekeeper.statusForShield(at: at(12, 9, 35)) == .reminder)
        gatekeeper.closeAfterCallback(at: at(12, 9, 35))
        #expect(shield.log == ["open 10", "close"])
        #expect(gatekeeper.status(at: at(12, 9, 35)) == .reminder)
        try gatekeeper.goOn(at: at(12, 9, 40))
        #expect(gatekeeper.status(at: at(12, 19)) == .untilReminder(at(12, 19, 40)))
    }

    /// The end of a session decides when the break is over, so a callback doesn't move it.
    @Test func anEarlyCallbackDoesNotShortenASession() throws {
        try gatekeeper.startSession(minutes: 10, at: at(12))
        let state = store.load()
        gatekeeper.closeAfterCallback(at: at(12, 9, 45))
        #expect(shield.log == ["open 10", "close"] && store.load() == state)
    }

    @Test func aLostCallbackIsMadeUpFor() throws {
        store.save(reminders())
        try gatekeeper.goOn(at: at(12))
        gatekeeper.closeIfDue(at: at(12, 9, 50))
        #expect(shield.log == ["open 10"])
        gatekeeper.closeIfDue(at: at(12, 30))
        #expect(shield.log == ["open 10", "close"])
    }

    /// Nothing opens without an end, whatever the clock says.
    @Test func aChangedClockNeverKeepsTheAppsOpen() throws {
        store.save(reminders(30))
        try gatekeeper.goOn(at: at(12))
        #expect(gatekeeper.status(at: at(9)) == .reminder)
        #expect(gatekeeper.status(at: at(12, day: 9)) == .reminder)
        #expect(gatekeeper.status(at: at(12, day: 11)) == .reminder)
    }

    @Test func runsOnPastMidnight() throws {
        store.save(reminders(30))
        try gatekeeper.goOn(at: at(23, 50))
        #expect(gatekeeper.status(at: at(0, 10, day: 11)) == .untilReminder(at(0, 20, day: 11)))
        let moment = Moment(of: store.load(), reach: nil, at: at(0, 10, day: 11), calendar: berlin)
        #expect(moment.changesAt == at(0, 20, day: 11))
        #expect(Moment(of: reminders(), reach: nil, at: at(12), calendar: berlin).changesAt == at(0, day: 11))
    }

    // MARK: Changing the method

    /// Otherwise it would be the way around a break or a spent budget.
    @Test func theMethodCannotChangeWhileADealIsRunning() throws {
        try gatekeeper.startSession(minutes: 10, at: at(12))
        for minute in [1, 9, 10, 19] {
            #expect(throws: SessionError.notAllowedNow) { try change(to: .reminders, at: at(12, minute)) }
        }
        try change(to: .reminders, at: at(12, 20))
        #expect(gatekeeper.status(at: at(12, 20)) == .reminder)
    }

    @Test func norAfterASpentBudgetUntilTomorrow() throws {
        store.save(BlockingState(budgetDay: DayKey(at(8), calendar: berlin), budgetUsedMinutes: 45))
        #expect(throws: SessionError.notAllowedNow) { try change(to: .reminders, at: at(12)) }
        try gatekeeper.useEmergencyPass(at: at(12))
        #expect(throws: SessionError.notAllowedNow) { try change(to: .reminders, at: at(12, 1)) }
        #expect(throws: SessionError.notAllowedNow) { try change(to: .reminders, at: at(23, 59)) }
        try change(to: .reminders, at: at(0, day: 11))
        #expect(gatekeeper.status(at: at(0, day: 11)) == .reminder)
    }

    /// The apps would stay open without a session, so they close. Nothing of the other method is left.
    @Test func changingToATimeClosesTheApps() throws {
        store.save(reminders(30))
        try gatekeeper.goOn(at: at(12))
        try change(to: .chooseTime, at: at(12, 5))
        #expect(shield.log == ["open 30", "close"])
        #expect(gatekeeper.status(at: at(12, 5)) == .ready(remainingMinutes: 45))
        #expect(BlockingPolicy.settingsLock(of: store.load(), at: at(12, 5), calendar: berlin) == nil)
        try change(to: .reminders, at: at(12, 6))
        #expect(gatekeeper.status(at: at(12, 6)) == .reminder)
    }

    /// Minutes with Reminders don't count, but what was used before stays used.
    @Test func whatWasUsedStaysUsed() throws {
        try gatekeeper.startSession(minutes: 30, at: at(8))
        try change(to: .reminders, at: at(9))
        try gatekeeper.goOn(at: at(9))
        try change(to: .chooseTime, at: at(10))
        #expect(gatekeeper.status(at: at(10)) == .ready(remainingMinutes: 15))
    }

    /// What the settings show only counts once they close, and leaving Aufblick closes them. So whoever goes to another app from there
    /// needs to know how the apps are then.
    @Test func theStatusAfterTheSettingsClose() throws {
        func after(_ state: BlockingState, _ method: BlockingMethod) -> BlockingStatus {
            SessionRules.status(with: state.settings.with(method), in: state, at: at(12), calendar: berlin)
        }
        let open = try SessionRules.goOn(in: reminders(), at: at(12), calendar: berlin)
        guard case .untilReminder = after(open, .reminders) else { Issue.record("Nothing changes"); return }
        #expect(after(open, .chooseTime) == .ready(remainingMinutes: 45))
        #expect(after(reminders(), .chooseTime) == .ready(remainingMinutes: 45))
        #expect(after(BlockingState(), .reminders) == .reminder)
        // What would end the day needs a yes, and leaving is none.
        #expect(after(reminders(used: 45), .chooseTime) == .reminder)
    }

    /// Lowering the budget behind the back of the question would end the day without a yes.
    @Test func changingToASpentBudgetNeedsAYes() throws {
        store.save(reminders(used: 45))
        let state = store.load()
        #expect(state.wouldBeSpent(with: state.settings.with(.chooseTime), at: at(12), calendar: berlin))
        #expect(!state.wouldBeSpent(with: state.settings.with(.reminders), at: at(12), calendar: berlin))
        #expect(throws: SessionError.needsConfirmation) { try change(to: .chooseTime, at: at(12)) }
        #expect(store.load() == state)
        try change(to: .chooseTime, confirmed: true, at: at(12))
        #expect(gatekeeper.status(at: at(12)) == .limitReached(resetsAt: at(0, day: 11)))
    }

    /// The screen has named the end already.
    @Test func anotherTimeCountsFromTheNextReminderOn() throws {
        store.save(reminders(10))
        try gatekeeper.goOn(at: at(12))
        try change(to: .reminders, every: 30, at: at(12, 5))
        #expect(shield.log == ["open 10"])
        #expect(gatekeeper.status(at: at(12, 5)) == .untilReminder(at(12, 10)))
        try gatekeeper.goOn(at: at(12, 10))
        #expect(gatekeeper.status(at: at(12, 11)) == .untilReminder(at(12, 40)))
    }

    @Test func onlyTheOfferedTimesCount() {
        store.save(reminders())
        for minutes in [-5, 0, 7, 60] {
            #expect(throws: SessionError.reminderNotOffered) { try change(to: .reminders, every: minutes, at: at(12)) }
        }
        #expect(SessionRules.reminderChoices == [5, 10, 15, 30])
        let shortest = BlockingSettings(reminderMinutes: 5), longest = BlockingSettings(reminderMinutes: 30)
        #expect(shortest.reminder(longer: false) == nil && shortest.reminder(longer: true) == 10)
        #expect(longest.reminder(longer: true) == nil && longest.reminder(longer: false) == 15)
    }

    /// There's no deal to protect, so nothing is locked, also while the apps are open.
    @Test func appsCanComeOffTheListAtAnyTime() throws {
        store.save(reminders(used: 45))
        try gatekeeper.goOn(at: at(12))
        let chosen: Choice = ["b"]
        var saved: Choice = ["a", "b"]
        #expect(try gatekeeper.changeProtectedApps(from: saved, to: chosen, at: at(12, 5)) { saved = $0 } == chosen)
        #expect(saved == chosen && shield.log == ["open 10"])
    }

    // MARK: What is stored

    private func decoded(_ json: String) throws -> BlockingState {
        try JSONDecoder().decode(BlockingState.self, from: Data(json.utf8))
    }

    @Test func survivesBeingStored() throws {
        store.save(reminders(15, used: 20))
        try gatekeeper.goOn(at: at(12))
        #expect(try JSONDecoder().decode(BlockingState.self, from: JSONEncoder().encode(store.load())) == store.load())
        #expect(store.load().method == .reminders && store.load().reminderMinutes == 15)
    }

    /// From before there were two, from a later version, or damaged: the stricter one counts, and everything else stays.
    @Test(arguments: [
        "", #""method":"somethingNew","#, #""method":7,"#, #""method":null,"reminderMinutes":null,"#,
        #""reminderMinutes":"ten","#, #""reminderMinutes":0,"#, #""reminderMinutes":100000,"#,
    ])
    func unknownValuesTakeNothingElseAlong(stored: String) throws {
        let state = try decoded("{\(stored)\"dailyBudgetMinutes\":60,\"budgetUsedMinutes\":20,\"lastChosenMinutes\":15}")
        #expect(state.method == .chooseTime && state.reminderMinutes == 10)
        #expect(state.dailyBudgetMinutes == 60 && state.budgetUsedMinutes == 20 && state.lastChosenMinutes == 15)
    }

    /// The lengths may change one day, but nobody loses their method for it.
    @Test func aStrangeTimeKeepsTheMethod() throws {
        #expect(try decoded(#"{"method":"reminders","reminderMinutes":20}"#) == BlockingState(method: .reminders))
    }

    // MARK: What someone was doing

    /// Nothing goes on behind the apps. The next reminder brings it up once, and then it's over.
    @Test func whatIsUnderWayWaitsForOneReminder() {
        var agenda = Agenda(today: TodayState(), toDos: ToDoList())
        func plan(_ now: Date) -> TodayState.Plan? { agenda.today.plan(at: now) }
        agenda.setAside(until: at(14), at: at(13, 50))
        #expect(plan(at(13, 50)) == nil)

        agenda.start(.idea(.freshAir), at: at(14))
        agenda.setAside(until: at(14, 15), at: at(14, 5))
        #expect(plan(at(14, 6))?.phase(at: at(14, 6)) == .later)
        #expect(plan(at(14, 15))?.offer == .idea(.freshAir) && plan(at(14, 15))?.phase(at: at(14, 15)) == .ready)
        agenda.setAside(until: at(14, 30), at: at(14, 20))
        #expect(plan(at(14, 21)) == nil && plan(at(14, 30)) == nil)
    }

    /// Screen Time may call back early, and another method closes the apps at once. So the plan doesn't wait any longer.
    @Test func whatWaitsComesForwardWhenTheAppsCloseEarlier() {
        for (offer, phase) in [(Offer.idea(.freshAir), TodayState.Plan.Phase.ready), (.idea(.callSomeone), .underWay)] {
            var agenda = Agenda(today: TodayState(), toDos: ToDoList())
            agenda.start(offer, at: at(14))
            agenda.setAside(until: at(14, 30), at: at(14, 5))
            agenda.bringPlanForward(at: at(14, 7))
            let plan = agenda.today.plan(at: at(14, 7))
            #expect(plan?.offer == offer && plan?.phase(at: at(14, 7)) == phase)
            // It was brought up once now.
            agenda.setAside(until: at(14, 40), at: at(14, 10))
            #expect(agenda.today.plan(at: at(14, 11)) == nil)
        }
    }

    /// What has begun keeps its countdown, and what is ready stays as it is.
    @Test func onlyWhatWaitsComesForward() {
        var agenda = Agenda(today: TodayState(), toDos: ToDoList())
        agenda.bringPlanForward(at: at(14))
        #expect(agenda.today.plan(at: at(14)) == nil)
        agenda.start(.idea(.freshAir), at: at(14))
        var before = agenda
        agenda.bringPlanForward(at: at(14, 5))
        #expect(agenda == before)
        agenda.planForAfterwards(.idea(.freshAir), from: at(14, 10))
        before = agenda
        agenda.bringPlanForward(at: at(14, 10))
        #expect(agenda == before)
    }
}
