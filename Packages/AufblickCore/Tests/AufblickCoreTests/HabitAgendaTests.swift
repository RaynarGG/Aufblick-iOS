import Foundation
import Testing
@testable import AufblickCore

private let berlin: Calendar = {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "Europe/Berlin")!
    return calendar
}()

/// January 10, 2027 is a Sunday.
private func at(_ hour: Int, _ minute: Int = 0, day: Int = 10) -> Date {
    berlin.date(from: DateComponents(year: 2027, month: 1, day: day, hour: hour, minute: minute))!
}

private func key(_ now: Date) -> DayKey { DayKey(now, calendar: berlin) }

private func agenda(toDos: String = "", habits: String = "", at now: Date = at(8)) -> Agenda {
    var agenda = Agenda(today: TodayState(), toDos: ToDoList(), habits: HabitList(), at: now, calendar: berlin)
    agenda.add(toDos, at: now, calendar: berlin)
    agenda.change(at: now) { $0.add(habits, on: key(now)) }
    return agenda
}

private extension Agenda {
    mutating func change(at now: Date = at(14), _ change: (inout HabitList) -> Void) { changeHabits(at: now, calendar: berlin, change) }
    mutating func check(_ index: Int, at now: Date = at(14)) { checkHabit(habits.items[index].id, on: key(now), at: now, calendar: berlin) }
    mutating func uncheck(_ index: Int, at now: Date = at(14)) { uncheckHabit(habits.items[index].id, on: key(now), at: now, calendar: berlin) }
    mutating func reload(habits: HabitList, at now: Date = at(14)) { reload(today: today, toDos: toDos, habits: habits, at: now, calendar: berlin) }
    func offer(_ index: Int) -> Offer { Offer(habits.items[index]) }
    func habit(at now: Date = at(14)) -> String? { today.habit(at: now, calendar: berlin).flatMap(text) }
    func onShield(at now: Date = at(14)) -> Offer? { today.offerOnShield(at: now, calendar: berlin) }
    func ideaCount(at now: Date = at(14)) -> Int { today.ideas(at: now, calendar: berlin).count }
    func afterwards(at now: Date = at(14)) -> [Offer] { offersForAfterwards(at: now, calendar: berlin) }
    private func text(_ offer: Offer) -> String? { if case .habit(_, let text) = offer { text } else { nil } }
}

private func stored(_ today: TodayState) throws -> String { String(decoding: try JSONEncoder().encode(today), as: UTF8.self) }

@Suite struct HabitOnTodayTests {
    @Test func takesOneOfTheThreeRows() {
        var agenda = agenda(habits: "Read\nRun")
        #expect(agenda.habit() == "Read")
        #expect(agenda.ideaCount() == 2)
        #expect(agenda.onShield() == agenda.offer(0))
        agenda.check(0)
        #expect(agenda.habit() == "Run")
        agenda.check(1)
        #expect(agenda.habit() == nil)
        #expect(agenda.ideaCount() == 3)
        agenda.uncheck(0)
        #expect(agenda.habit() == "Read")
        // Everything starts anew the next day, also if nobody opens Aufblick.
        #expect(agenda.habit(at: at(0, 0, day: 11)) == "Read")
    }

    @Test func theFirstToDoStaysAbove() {
        let agenda = agenda(toDos: "Dentist", habits: "Read")
        #expect(agenda.onShield() == Offer(agenda.toDos.open[0]))
        #expect(agenda.today.openOffer(selected: agenda.offer(0).id, at: at(14), calendar: berlin) == agenda.offer(0))
    }

    @Test func everyVisitBringsTheNextOne() {
        var agenda = agenda(habits: "Read\nRun\nSwim")
        let visits = (0..<7).map { _ in
            defer { agenda.leave(at: at(14), calendar: berlin) }
            return agenda.habit()
        }
        #expect(visits == ["Read", "Run", "Swim", "Read", "Run", "Swim", "Read"])
        // A new one comes up first, other ideas bring no other habit.
        agenda.change { $0.add("Draw", on: key(at(14))) }
        #expect(agenda.habit() == "Draw")
        agenda.changeToday { $0.showOtherIdeas(at: at(14), calendar: berlin) }
        #expect(agenda.habit() == "Draw")
    }

    /// Whoever set out to do something comes back to it. That's no new visit.
    @Test func nothingMovesOnDuringAPlan() {
        var agenda = agenda(habits: "Read\nRun")
        agenda.start(agenda.offer(0), at: at(14))
        agenda.leave(at: at(14, 1), calendar: berlin)
        #expect(agenda.habit(at: at(14, 2)) == "Read")
        #expect(agenda.onShield(at: at(14, 2)) == agenda.offer(0))
    }

    /// The shield can't read the habits. So it has to know today who comes first on another day.
    @Test func theShieldKnowsWhoseTurnItIsOnEveryDay() {
        var agenda = agenda(habits: "Workdays\nMonday\nSunday")
        for (index, days) in [[Weekday.tuesday, .wednesday, .thursday, .friday], [.monday], [.sunday]].enumerated() {
            agenda.change { $0.setWeekdays(Set(days), of: $0.items[index].id, from: key(at(8))) }
        }
        let names = (10...17).map { agenda.habit(at: at(14, day: $0)) }
        #expect(names == ["Sunday", "Monday", "Workdays", "Workdays", "Workdays", "Workdays", nil, "Sunday"])
    }

    /// The rest is nobody's business.
    @Test func allOthersStayInTheirList() throws {
        var agenda = agenda(habits: "secret one\nsecret two\nsecret three")
        func expectOnly(_ text: String?) throws {
            let stored = try stored(agenda.today)
            for other in ["one", "two", "three", "four"] { #expect(stored.contains("secret \(other)") == (other == text), "\(other)") }
        }
        try expectOnly("one")
        agenda.change { $0.rename($0.items[0].id, to: "secret four") }; try expectOnly("four")
        agenda.change { $0.delete($0.items[0].id) }; try expectOnly("two")
        agenda.change { $0.delete($0.items[0].id) }; try expectOnly("three")
        agenda.change { $0.delete($0.items[0].id) }; try expectOnly(nil)
        // Nothing that another version would have to understand stays behind either.
        #expect(try !stored(agenda.today).contains("abit"))
    }
}

@Suite struct DoingAHabitTests {
    @Test func finishingChecksItOffForToday() {
        var agenda = agenda(habits: "Read")
        let read = agenda.offer(0)
        agenda.start(read, at: at(14))
        #expect(agenda.onShield(at: at(14, 1)) == read)
        #expect(agenda.finish(at: at(14, 20), calendar: berlin) == read)
        #expect(agenda.habits.items[0].isDone(on: key(at(14))))
        #expect(agenda.today.plan(at: at(14, 21)) == nil)
        #expect(agenda.doneCount(at: at(15), calendar: berlin) == 1)
        #expect(agenda.doneCount(at: at(15, day: 11), calendar: berlin) == 0)
    }

    /// Someone begins before midnight and is done after it. It was the evening's habit, and tomorrow's is still to come.
    @Test func acrossMidnight() {
        var agenda = agenda(habits: "Read")
        agenda.start(agenda.offer(0), at: at(23, 50))
        agenda.finish(at: at(0, 10, day: 11), calendar: berlin)
        #expect(agenda.habits.items[0].isDone(on: key(at(23))))
        #expect(!agenda.habits.items[0].isDone(on: key(at(0, day: 11))))
        #expect(agenda.habit(at: at(0, 11, day: 11)) == "Read")
    }

    /// The plan for afterwards begins at the end of the session. Whoever is done sooner is done today.
    @Test func aPlanThatBeginsTomorrowIsDoneToday() {
        var agenda = agenda(habits: "Read")
        agenda.planForAfterwards(agenda.offer(0), from: at(0, 5, day: 11))
        agenda.finish(at: at(23, 55), calendar: berlin)
        #expect(agenda.habits.items[0].isDone(on: key(at(23))))
    }

    /// Reminders move a plan that has begun to the next one, which comes after midnight.
    @Test func acrossMidnightWithAReminderInBetween() {
        var agenda = agenda(habits: "Read")
        agenda.start(agenda.offer(0), at: at(23, 40))
        agenda.setAside(until: at(0, 5, day: 11), at: at(23, 50))
        agenda.bringPlanForward(at: at(0, 4, day: 11))
        agenda.finish(at: at(0, 20, day: 11), calendar: berlin)
        #expect(agenda.habits.items[0].isDone(on: key(at(23))))
        #expect(!agenda.habits.items[0].isDone(on: key(at(0, day: 11))))
    }

    /// Only meant for Sundays and chosen on one. Without a word about it, that Sunday would stay empty and Monday get a check.
    @Test(arguments: [true, false]) func acrossMidnightWithASessionInBetween(hasBegun: Bool) throws {
        var agenda = agenda(habits: "Read")
        agenda.change { $0.setWeekdays([.sunday], of: $0.items[0].id, from: key(at(14))) }
        if hasBegun { agenda.start(agenda.offer(0), at: at(23, 40)) }
        agenda.planForAfterwards(agenda.offer(0), from: at(0, 5, day: 11), at: at(23, 50))
        // The app may be closed meanwhile.
        let today = try JSONDecoder().decode(TodayState.self, from: JSONEncoder().encode(agenda.today))
        agenda = Agenda(today: today, toDos: agenda.toDos, habits: agenda.habits, record: agenda.record, at: at(0, 20, day: 11), calendar: berlin)
        agenda.finish(at: at(0, 20, day: 11), calendar: berlin)
        #expect(agenda.habits.items[0].isDone(on: key(at(23))))
        #expect(!agenda.habits.items[0].isDone(on: key(at(0, day: 11))))
    }

    /// The evening before belongs to another plan, so it says nothing about this one.
    @Test func aPlanOnlyKeepsItsOwnBeginning() {
        var agenda = agenda(habits: "Read\nRun")
        agenda.start(agenda.offer(0), at: at(23, 40))
        agenda.planForAfterwards(agenda.offer(1), from: at(0, 30, day: 11), at: at(0, 10, day: 11))
        agenda.finish(at: at(0, 40, day: 11), calendar: berlin)
        #expect(agenda.habits.items[1].isDone(on: key(at(0, day: 11))))
    }

    @Test func checkingItOffInTheListEndsItToo() {
        var agenda = agenda(habits: "Read\nRun")
        agenda.start(agenda.offer(0), at: at(14))
        agenda.check(1)
        #expect(agenda.today.plan(at: at(14))?.offer == agenda.offer(0))
        agenda.check(0)
        #expect(agenda.today.plan(at: at(14)) == nil)
    }

    @Test func thePlanFollowsTheList() {
        var agenda = agenda(habits: "Read")
        let id = agenda.habits.items[0].id
        agenda.start(agenda.offer(0), at: at(14))
        agenda.change { $0.rename(id, to: "Read more") }
        #expect(agenda.today.plan(at: at(14))?.offer == .habit(id, text: "Read more"))
        // Not meant for today any more, but someone is doing it.
        agenda.change { $0.setWeekdays([.monday], of: id, from: key(at(14))) }
        #expect(agenda.today.plan(at: at(14)) != nil)
        agenda.change { $0.delete(id) }
        #expect(agenda.today.plan(at: at(14)) == nil)
        agenda.reload(habits: agenda.habits)
        agenda.change { $0.undoDelete() }
        #expect(agenda.today.plan(at: at(14))?.offer == .habit(id, text: "Read more"))
        agenda.change { $0.delete(id) }
        agenda.start(.idea(.dishes), at: at(14, 1))
        agenda.change { $0.undoDelete() }
        #expect(agenda.today.plan(at: at(14, 1))?.offer == .idea(.dishes))
    }

    @Test func afterwardsOffersOneAndKeepsASmallIdea() {
        var agenda = agenda(toDos: "Dentist\nTaxes", habits: "Read\nRun")
        func isIdea(_ offer: Offer) -> Bool { if case .idea = offer { true } else { false } }
        #expect(agenda.afterwards().prefix(2) == [Offer(agenda.toDos.open[0]), agenda.offer(0)])
        #expect(agenda.afterwards().count == 3 && isIdea(agenda.afterwards()[2]))
        // Under way, it stays on top, and no second habit joins it.
        agenda.start(agenda.offer(1), at: at(14))
        #expect(agenda.afterwards().prefix(2) == [agenda.offer(1), Offer(agenda.toDos.open[0])])
        #expect(agenda.afterwards().count == 3 && isIdea(agenda.afterwards()[2]))
    }
}

@Suite struct UnreadableHabitsTests {
    @Test func whatIsOnOfferAndPlannedStays() throws {
        var last = agenda(habits: "Read\nRun")
        last.start(last.offer(1), at: at(14))
        let read = last.habits
        var agenda = Agenda(today: TodayState(), toDos: ToDoList(), habits: .unread, at: at(14), calendar: berlin)
        agenda.reload(today: last.today, toDos: ToDoList(), habits: .unread, at: at(14, 1), calendar: berlin)
        #expect(agenda.habit() == "Read")
        #expect(agenda.onShield(at: at(14, 1)) == last.offer(1))
        #expect(agenda.today == last.today)

        // What is written now joins behind it, and what is checked off is done.
        agenda.change { $0.add("New", on: key(at(14))) }
        #expect(agenda.habit() == "Read")
        agenda.checkHabit(read.items[0].id, on: key(at(14)), at: at(14), calendar: berlin)
        #expect(agenda.habit() == "New")
        #expect(agenda.habit(at: at(14, day: 11)) == "Read")
        agenda.finish(at: at(14, 5), calendar: berlin)
        #expect(agenda.today.plan(at: at(14, 5)) == nil)

        var habits = agenda.habits
        habits.putFirst(read.items)
        agenda.reload(habits: habits)
        #expect(agenda.habits.items.map(\.text) == ["Read", "Run", "New"])
        #expect(agenda.habits.items.map { $0.isDone(on: key(at(14))) } == [true, true, false])
        #expect(agenda.habit() == "New")
    }

    /// Once it was read, the list has the last word.
    @Test func whatIsGoneLeaves() {
        let last = agenda(habits: "Read")
        var agenda = last
        agenda.reload(habits: HabitList())
        #expect(agenda.habit() == nil)
        #expect(agenda.today == TodayState())
    }
}

/// Both directions: an update mustn't lose anything, and neither may whoever goes back to the version before.
@Suite struct VersionTests {
    /// Written by the code of version 1.1.0 itself.
    static let from110 = """
        {"storedInterests":["sport","music"],"storedSeen":["hum","pushUps","createSomething"],"storedDone":["dishes"],\
        "storedPlan":{"startedAt":821278800,"idea":"drinkWater"},"storedEnergy":1,"storedOnTop":["hum"],\
        "storedHidden":["laundry"],"day":"2027-01-10","storedToDo":{"toDo":"81EFF486-868E-491C-8412-0A97630299EF",\
        "text":"Call the dentist"}}
        """

    @Test func readsWhatVersion110Stored() throws {
        let today = try JSONDecoder().decode(TodayState.self, from: Data(Self.from110.utf8))
        #expect(today.energy(at: at(15), calendar: berlin) == .medium)
        #expect(today.done(at: at(15), calendar: berlin) == [.dishes])
        #expect(today.hidden == [.laundry])
        #expect(today.interests == [.sport, .music])
        #expect(today.plan(at: at(15))?.offer == .idea(.drinkWater))
        #expect(today.firstToDo != nil)
        #expect(today.habit(at: at(15), calendar: berlin) == nil)
        // Nobody who has no habit stores anything new.
        func fields(_ data: Data) throws -> NSDictionary {
            var fields = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
            // A set has no order.
            fields["storedInterests"] = (fields["storedInterests"] as? [String])?.sorted()
            return fields as NSDictionary
        }
        #expect(try fields(Data(Self.from110.utf8)) == fields(JSONEncoder().encode(today)))
    }

    /// Damaged or from a later version: only the habits are missing then.
    @Test(arguments: [#""soon""#, #"[{"habit":{"habit":"x"}}]"#, "7"]) func oddHabitsTakeNothingElseAlong(habits: String) throws {
        let data = Data((Self.from110.dropLast() + #","storedHabits":\#(habits),"storedSeenHabits":\#(habits)}"#).utf8)
        let today = try JSONDecoder().decode(TodayState.self, from: data)
        #expect(try today == JSONDecoder().decode(TodayState.self, from: Data(Self.from110.utf8)))
    }
}
