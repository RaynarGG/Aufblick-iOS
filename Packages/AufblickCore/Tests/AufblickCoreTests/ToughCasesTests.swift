import Foundation
import Testing
@testable import AufblickCore

/// Cases an independent tester broke the first version with: changed clocks, lost callbacks, old data.
private func calendar(_ zone: String, _ identifier: Calendar.Identifier = .gregorian) -> Calendar {
    var calendar = Calendar(identifier: identifier)
    calendar.timeZone = TimeZone(identifier: zone)!
    return calendar
}

private let berlin = calendar("Europe/Berlin")
/// Already the next day when it's afternoon in Berlin.
private let kiritimati = calendar("Pacific/Kiritimati")

private func at(_ hour: Int, _ minute: Int = 0, _ second: Int = 0, day: Int = 10) -> Date {
    berlin.date(from: DateComponents(year: 2027, month: 1, day: day, hour: hour, minute: minute, second: second))!
}

private final class RecordingShield: AppShield {
    struct Refused: Error {}
    var refuses = false
    var isOpen = false
    var whileOpening: () -> Void = {}

    func openApps(from start: Date, until end: Date) throws {
        whileOpening()
        if refuses { throw Refused() }
        isOpen = true
    }

    func closeApps() { isOpen = false }
}

@Suite struct ChangedClockTests {
    @Test func aClockSetBackDoesNotKeepAppsOpen() throws {
        let state = try SessionRules.start(minutes: 10, in: BlockingState(), at: at(14), calendar: berlin)
        #expect(!BlockingPolicy.status(of: state, at: at(14, day: 9), calendar: berlin).appsAreOpen)
    }

    @Test func aClockSetBackDoesNotStretchTheBreakOrThePass() throws {
        var state = try SessionRules.start(minutes: 2, in: BlockingState(), at: at(14), calendar: berlin)
        #expect(BlockingPolicy.status(of: state, at: at(14, day: 9), calendar: berlin) == .ready(remainingMinutes: 43))
        state = try SessionRules.useEmergencyPass(in: state, at: at(14, 3), calendar: berlin)
        #expect(!BlockingPolicy.status(of: state, at: at(14, day: 9), calendar: berlin).appsAreOpen)
    }

    @Test func aFewSecondsOfClockCorrectionChangeNothing() throws {
        let state = try SessionRules.start(minutes: 2, in: BlockingState(), at: at(14), calendar: berlin)
        #expect(BlockingPolicy.status(of: state, at: at(13, 59, 50), calendar: berlin) == .session(until: at(14, 2)))
    }

    @Test func budgetSpentTomorrowStillCountsToday() throws {
        var state = BlockingState(dailyBudgetMinutes: 30)
        state = try SessionRules.start(minutes: 30, in: state, at: at(12, day: 11), calendar: berlin)
        #expect(BlockingPolicy.status(of: state, at: at(14), calendar: berlin) == .limitReached(resetsAt: at(0, day: 12)))
    }

    /// A phone with a wrong date must not lock its owner out for years once the date is corrected.
    @Test func aDayFarInTheFutureDoesNotCount() {
        let state = BlockingState(budgetDay: DayKey(value: "2031-01-01"), budgetUsedMinutes: 45)
        #expect(state.remainingMinutes(at: at(14), calendar: berlin) == 45)
    }

    @Test func switchingTimeZonesBackAndForthGivesNoNewBudget() throws {
        var state = BlockingState(dailyBudgetMinutes: 30)
        state = try SessionRules.start(minutes: 10, in: state, at: at(14), calendar: kiritimati)
        state = try SessionRules.start(minutes: 10, in: state, at: at(15), calendar: berlin)
        #expect(state.remainingMinutes(at: at(16), calendar: berlin) == 10)
        #expect(state.remainingMinutes(at: at(16), calendar: kiritimati) == 10)
    }

    @Test func switchingBackGivesNoSecondPass() throws {
        let spent = BlockingState(dailyBudgetMinutes: 0)
        let used = try SessionRules.useEmergencyPass(in: spent, at: at(14), calendar: kiritimati)
        #expect(!SessionRules.canUseEmergencyPass(in: used, at: at(15), calendar: berlin))
    }

    @Test func anotherCalendarSystemKeepsTheDay() throws {
        let state = try SessionRules.start(minutes: 30, in: BlockingState(), at: at(10), calendar: berlin)
        #expect(state.usedMinutes(at: at(12), calendar: calendar("Europe/Berlin", .buddhist)) == 30)
    }
}

@Suite struct LostCallbackTests {
    private let shield = RecordingShield()
    private let store: BlockingStateStore
    private let defaults: UserDefaults
    private let gatekeeper: Gatekeeper

    init() throws {
        defaults = try #require(UserDefaults(suiteName: "tough.\(UUID().uuidString)"))
        store = BlockingStateStore(defaults: defaults)
        gatekeeper = Gatekeeper(store: store, reaches: ReachStore(defaults: defaults), shield: shield, calendar: berlin)
    }

    /// The old schedule may already be gone when Screen Time refuses the new one.
    @Test func aRefusedOpeningClosesApps() throws {
        try gatekeeper.startSession(minutes: 10, at: at(10))
        shield.refuses = true
        #expect(throws: RecordingShield.Refused.self) { try gatekeeper.startSession(minutes: 2, at: at(12)) }
        #expect(!shield.isOpen)
        #expect(gatekeeper.status(at: at(12)) == .ready(remainingMinutes: 35))
    }

    /// Replacing a schedule can wake the monitor, which must already see the new session.
    @Test func theMonitorSeesTheNewSessionWhileAppsOpen() throws {
        var seen: BlockingStatus?
        shield.whileOpening = { [gatekeeper] in seen = gatekeeper.status(at: at(10)) }
        try gatekeeper.startSession(minutes: 10, at: at(10))
        #expect(seen == .session(until: at(10, 10)))
    }

    @Test(arguments: [2, 5, 10, 15, 30]) func everySessionGetsASecondCallback(minutes: Int) {
        let end = at(10).addingTimeInterval(Double(minutes) * 60)
        let plan = MonitorPlan(from: at(10), until: end)
        #expect(plan.intervalEnd.addingTimeInterval(-plan.warning) == end)
        #expect(plan.warning >= 60)
        #expect(plan.intervalEnd.timeIntervalSince(plan.intervalStart) >= 15 * 60)
    }

    @Test func theShieldOffersALengthThePickerAlsoHas() {
        store.save(BlockingState(budgetDay: DayKey(at(10), calendar: berlin), budgetUsedMinutes: 33, lastChosenMinutes: 15))
        #expect(gatekeeper.suggestedMinutes(at: at(11)) == 10)
    }

    @Test func aSmallRestIsNotRememberedAsTheUsualLength() throws {
        store.save(BlockingState(budgetDay: DayKey(at(10), calendar: berlin), budgetUsedMinutes: 44))
        try gatekeeper.startSession(minutes: 1, at: at(11))
        #expect(gatekeeper.suggestedMinutes(at: at(9, day: 11)) == 5)
    }

    @Test func dataFromAnOlderVersionKeepsWhatItHas() {
        let json = #"{"dailyBudgetMinutes":20,"budgetUsedMinutes":20,"budgetDay":"2027-01-10"}"#
        defaults.set(Data(json.utf8), forKey: BlockingStateStore.key)
        #expect(store.load().remainingMinutes(at: at(12), calendar: berlin) == 0)
        #expect(store.load().lastChosenMinutes == 5)
    }
}
