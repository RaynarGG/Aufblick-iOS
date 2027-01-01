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

/// An open screen looks again whenever its moment is over.
@Suite struct MomentTests {
    private func moment(_ state: BlockingState, _ reach: Reach? = nil, at now: Date) -> Moment {
        Moment(of: state, reach: reach, at: now, calendar: berlin)
    }

    private func changes(_ state: BlockingState, _ reach: Reach? = nil, after now: Date, count: Int) -> [Date] {
        var moments = [moment(state, reach, at: now)]
        while moments.count < count { moments.append(moment(state, reach, at: moments.last!.changesAt)) }
        return moments.map(\.changesAt)
    }

    /// Nobody does anything, but what was used yesterday doesn't count any more.
    @Test func aNewDayCountsAlthoughNothingRuns() {
        #expect(changes(usedToday(15), after: at(12), count: 2) == [at(0, day: 11), at(0, day: 12)])
        #expect(changes(usedToday(45), after: at(12), count: 2) == [at(0, day: 11), at(0, day: 12)])
    }

    @Test func sessionBreakAndMidnightFollowEachOther() throws {
        let state = try SessionRules.start(minutes: 10, in: usedToday(0), at: at(12), calendar: berlin)
        #expect(changes(state, after: at(12, 1), count: 3) == [at(12, 10), at(12, 20), at(0, day: 11)])
    }

    @Test func aBreakCanEndAfterMidnight() throws {
        let state = try SessionRules.start(minutes: 30, in: BlockingState(), at: at(23, 40), calendar: berlin)
        #expect(
            changes(state, after: at(23, 50), count: 3) == [at(0, day: 11), at(0, 10, day: 11), at(0, 40, day: 11)])
    }

    @Test func theEmergencyPassEnds() throws {
        let state = try SessionRules.useEmergencyPass(in: usedToday(45), at: at(12), calendar: berlin)
        #expect(changes(state, after: at(12, 1), count: 2) == [at(12, 3), at(0, day: 11)])
    }

    @Test func whatSomeoneReachedForEnds() {
        let reach = Reach(kind: .app, token: Data(), at: at(12))
        #expect(changes(usedToday(15), reach, after: at(12, 2), count: 2) == [at(12, 5), at(0, day: 11)])
        #expect(moment(usedToday(15), reach, at: at(12, 4)).reach == reach)
        #expect(moment(usedToday(15), reach, at: at(12, 5)).reach == nil)
    }

    /// An open screen never shows something that is over, and never draws again for nothing.
    @Test func missNothing() throws {
        for _ in 0..<100 {
            var state = BlockingState(
                method: BlockingMethod.allCases.randomElement()!, dailyBudgetMinutes: [15, 45].randomElement()!)
            var now = at(21).addingTimeInterval(.random(in: 0...10_000))
            for _ in 0..<3 {
                if let next = try? SessionRules.start(minutes: [5, 10, 30].randomElement()!, in: state, at: now, calendar: berlin) {
                    state = next
                } else if let next = try? SessionRules.useEmergencyPass(in: state, at: now, calendar: berlin) {
                    state = next
                } else if let next = try? SessionRules.goOn(in: state, at: now, calendar: berlin) {
                    state = next
                }
                now += .random(in: 0...1_500)
            }
            let reach = Bool.random() ? Reach(kind: .app, token: Data(), at: now) : nil
            var start = now
            while start < at(12, day: 12) {
                let end = moment(state, reach, at: start).changesAt
                try #require(end > start)
                let last = end.addingTimeInterval(-0.001)
                #expect(moment(state, reach, at: start) == moment(state, reach, at: last), "\(state) from \(start) to \(end)")
                #expect(moment(state, reach, at: last) != moment(state, reach, at: end), "\(state) at \(end)")
                #expect(state.usedMinutes(at: start, calendar: berlin) == state.usedMinutes(at: last, calendar: berlin))
                start = end
            }
        }
    }

    /// Whoever changes the clock doesn't wait for the end that was planned before.
    @Test func aChangedClockIsAnotherMoment() throws {
        let state = try SessionRules.start(minutes: 10, in: usedToday(0), at: at(12), calendar: berlin)
        #expect(moment(state, at: at(12, 5)) != moment(state, at: at(11)))
        #expect(moment(state, at: at(12, 5)) != moment(state, at: at(12, 15)))
        #expect(moment(usedToday(0), at: at(12)) != moment(usedToday(0), at: at(12, day: 11)))
        // Nothing to draw again, because the same session still runs.
        #expect(moment(state, at: at(12, 5)) == moment(state, at: at(12, 2)))
    }

    /// A budget of zero can't be chosen, but damaged data could contain it. Then every midnight ends in the same limit.
    @Test(.timeLimit(.minutes(1))) func endsEvenIfTheLimitNeverDoes() {
        #expect(changes(BlockingState(dailyBudgetMinutes: 0), after: at(12), count: 2) == [at(0, day: 11), at(0, day: 12)])
    }
}
