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

private func status(_ state: BlockingState, _ now: Date) -> BlockingStatus {
    BlockingPolicy.status(of: state, at: now, calendar: berlin)
}

@Suite struct SessionTests {
    @Test func breakIsAsLongAsTheSession() throws {
        let state = try SessionRules.start(minutes: 10, in: BlockingState(), at: at(14), calendar: berlin)
        #expect(status(state, at(14, 9)) == .session(until: at(14, 10)))
        #expect(status(state, at(14, 10)) == .pause(until: at(14, 20)))
        #expect(status(state, at(14, 20)) == .ready(remainingMinutes: 35))
    }

    @Test func cannotStartDuringSessionOrBreak() throws {
        let state = try SessionRules.start(minutes: 10, in: BlockingState(), at: at(14), calendar: berlin)
        for now in [at(14, 5), at(14, 15)] {
            #expect(throws: SessionError.notAllowedNow) {
                try SessionRules.start(minutes: 2, in: state, at: now, calendar: berlin)
            }
        }
    }

    @Test(arguments: [0, -5, 46]) func rejectsLengthsOutsideTheBudget(minutes: Int) {
        #expect(throws: SessionError.exceedsBudget) {
            try SessionRules.start(minutes: minutes, in: BlockingState(), at: at(14), calendar: berlin)
        }
    }

    @Test(arguments: [(45, [2, 5, 10, 15, 30]), (12, [2, 5, 10]), (1, [1]), (0, [])])
    func choicesFitTheRemainingBudget(remaining: Int, expected: [Int]) {
        #expect(SessionRules.availableChoices(remainingMinutes: remaining) == expected)
    }
}

@Suite struct BudgetTests {
    @Test func lastSessionRunsOutBeforeTheLimitApplies() throws {
        let state = try SessionRules.start(
            minutes: 5, in: BlockingState(dailyBudgetMinutes: 5), at: at(14), calendar: berlin)
        #expect(status(state, at(14, 4)) == .session(until: at(14, 5)))
        #expect(status(state, at(14, 5)) == .limitReached(resetsAt: at(0, day: 11)))
    }

    @Test func budgetResetsAtLocalMidnight() throws {
        let state = try SessionRules.start(
            minutes: 5, in: BlockingState(dailyBudgetMinutes: 5), at: at(14), calendar: berlin)
        #expect(status(state, at(0, day: 11)) == .ready(remainingMinutes: 5))
    }

    @Test func breakContinuesAcrossMidnight() throws {
        let state = try SessionRules.start(minutes: 30, in: BlockingState(), at: at(23, 40), calendar: berlin)
        #expect(status(state, at(0, 5, day: 11)) == .session(until: at(0, 10, day: 11)))
        #expect(status(state, at(0, 15, day: 11)) == .pause(until: at(0, 40, day: 11)))
    }

    @Test func midnightIsCorrectWhenClocksChange() {
        // 28 March 2027 has only 23 hours in Berlin.
        let noon = berlin.date(from: DateComponents(year: 2027, month: 3, day: 28, hour: 12))!
        let next = berlin.date(from: DateComponents(year: 2027, month: 3, day: 29))!
        #expect(BlockingPolicy.nextMidnight(after: noon, calendar: berlin) == next)
    }
}

@Suite struct EmergencyPassTests {
    @Test func opensThreeMinutesOnceADay() throws {
        let session = try SessionRules.start(minutes: 15, in: BlockingState(), at: at(14), calendar: berlin)
        let state = try SessionRules.useEmergencyPass(in: session, at: at(14, 16), calendar: berlin)
        #expect(status(state, at(14, 18)) == .emergency(until: at(14, 19)))
        #expect(status(state, at(14, 19)) == .pause(until: at(14, 30)))
        #expect(throws: SessionError.emergencyPassUsed) {
            try SessionRules.useEmergencyPass(in: state, at: at(14, 20), calendar: berlin)
        }
    }

    @Test func isNotOfferedWhileASessionCouldStart() {
        #expect(!SessionRules.canUseEmergencyPass(in: BlockingState(), at: at(14), calendar: berlin))
    }

    @Test func isAvailableAgainTheNextDay() {
        let state = BlockingState(dailyBudgetMinutes: 0, emergencyPassDay: DayKey(at(14), calendar: berlin))
        #expect(!SessionRules.canUseEmergencyPass(in: state, at: at(20), calendar: berlin))
        #expect(SessionRules.canUseEmergencyPass(in: state, at: at(8, day: 11), calendar: berlin))
    }
}

@Suite struct MonitorPlanTests {
    @Test(arguments: [2, 5, 10, 15]) func shortSessionsEndOnTheWarning(minutes: Int) throws {
        let end = at(14, minutes)
        let plan = MonitorPlan(from: at(14), until: end)
        let warning = try #require(plan.warning)
        #expect(plan.intervalEnd.timeIntervalSince(plan.intervalStart) >= 15 * 60)
        #expect(plan.intervalEnd.addingTimeInterval(-warning) == end)
    }

    @Test func longSessionsEndWithTheInterval() {
        let plan = MonitorPlan(from: at(14), until: at(14, 30))
        #expect(plan.warning == nil)
        #expect(plan.intervalEnd == at(14, 30))
    }
}

@Suite struct StoreTests {
    @Test func roundTripsAndSurvivesDamagedData() throws {
        let name = "test.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        let store = BlockingStateStore(defaults: defaults)
        #expect(store.load() == BlockingState())

        let state = try SessionRules.start(minutes: 10, in: BlockingState(), at: at(14), calendar: berlin)
        store.save(state)
        #expect(store.load() == state)

        defaults.set(Data("broken".utf8), forKey: BlockingStateStore.key)
        #expect(store.load() == BlockingState())
    }
}
