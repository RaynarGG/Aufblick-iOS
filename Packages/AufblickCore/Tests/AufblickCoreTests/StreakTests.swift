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

private func day(_ number: Int) -> DayKey { DayKey(value: String(format: "2027-01-%02d", number)) }

private func record(_ days: Int...) -> DayRecord {
    var record = DayRecord()
    for number in days { record.add(.idea(.run), on: day(number)) }
    return record
}

@Suite struct StreakTests {
    @Test func countsDaysAndTodayNeverEndsIt() {
        #expect(record().streak(on: day(10)).current == 0)
        #expect(record(10).streak(on: day(10)).current == 1)
        #expect(record(7, 8, 9).streak(on: day(10)).current == 3)
        #expect(record(7, 8, 9, 10).streak(on: day(10)).current == 4)
        #expect(record(7, 8).streak(on: day(10)).current == 0)
        #expect(record(5, 6, 8, 9).streak(on: day(10)).current == 2)
    }

    @Test func theLongestStays() {
        let streak = record(1, 2, 3, 4, 7, 9, 10).streak(on: day(10))
        #expect(streak.current == 2 && streak.longest == 4)
        #expect(record().streak(on: day(10)).longest == 0)
        #expect(record(8, 9, 10).streak(on: day(10)).longest == 3)
    }

    /// A clock that was ahead: these days count once they're there.
    @Test func daysToComeDoNotCount() {
        let days = record(9, 10, 11, 12, 13)
        #expect(days.streak(on: day(10)).current == 2)
        #expect(days.streak(on: day(10)).longest == 2)
        #expect(days.streak(on: day(13)).current == 5)
    }

    /// Never red, never crossed out: what comes before the first day wasn't even empty.
    @Test func theLastSevenDays() {
        let week = record(6, 7, 9, 12).streak(on: day(10)).week
        #expect(week.map(\.day) == (4...10).map(day))
        #expect(week.map(\.state) == [.before, .before, .done, .done, .open, .done, .open])
        #expect(record().streak(on: day(10)).week.map(\.state) == Array(repeating: .before, count: 6) + [.open])
    }

    @Test func overMonthsAndYears() {
        var record = DayRecord()
        for number in 20_000...20_800 { record.add(.idea(.run), on: DayKey(number: number)) }
        #expect(record.streak(on: DayKey(number: 20_800)).current == 801)
    }
}

@Suite struct DayRecordTests {
    @Test func takingBackTheOnlyOneTakesTheDayBack() {
        let toDo = Offer.ID.toDo(UUID()), habit = Offer.ID.habit(UUID())
        var record = record(9)
        record.add(toDo, on: day(10))
        record.add(habit, on: day(10))
        record.add(habit, on: day(10))
        #expect(record.count(on: day(10)) == 2)
        record.takeBack(toDo, on: day(10))
        #expect(record.days == [day(9), day(10)])
        record.takeBack(toDo, on: day(10))
        #expect(record.count(on: day(10)) == 1)
        record.takeBack(habit, on: day(10))
        #expect(record.days == [day(9)])
        #expect(record.count(on: day(10)) == 0)
        // Nothing is known any more about what it was. So nobody can take such a day back.
        record.add(habit, on: day(12))
        record.forget(on: day(12))
        record.takeBack(.idea(.run), on: day(9))
        #expect(record.days == [day(9), day(12)])
    }

    /// The days stay for good, but what it was only as long as it can be taken back.
    @Test func onlyTheDaysStay() throws {
        let id = UUID()
        var record = DayRecord()
        for number in 1...9 { record.add(.toDo(id), on: day(number)) }
        record.add(.idea(.run), on: day(10))
        record.forget(on: day(10))
        let stored = String(decoding: try JSONEncoder().encode(record), as: UTF8.self)
        #expect(stored.components(separatedBy: id.uuidString).count == 2)
        #expect(record.days.count == 10)
        // Flying west brings yesterday back.
        #expect(record.count(on: day(9)) == 1)
    }

    @Test func survivesBeingStored() throws {
        let file = FileManager.default.temporaryDirectory.appending(path: "days-\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: file) }
        let storage = Storage<DayRecord>.file(at: file, empty: DayRecord())
        #expect(try storage.load() == DayRecord())
        let record = record(3, 9, 10)
        try storage.save(record)
        #expect(try storage.load() == record)
    }

    /// Losing what it was costs a number for today. Losing the days would cost the streak, so nobody may write over those.
    @Test func readsWhatIsStored() throws {
        func read(_ json: String) throws -> DayRecord { try JSONDecoder().decode(DayRecord.self, from: Data(json.utf8)) }
        let today = #"{"days":["2027-01-09","2027-01-10"],"recent":{"2027-01-10":["idea.run","later.thing"]},"knowsEarlier":true,"new":1}"#
        #expect(try read(today).streak(on: day(10)).current == 2)
        #expect(try read(today).count(on: day(10)) == 2)
        #expect(try read(#"{"days":["2027-01-10","?"],"recent":7}"#).streak(on: day(10)).current == 1)
        for json in ["{}", #"{"days":7}"#, "[]", ""] { #expect(throws: (any Error).self) { try read(json) } }
    }

    @Test func whatHappensBeforeItIsReadIsAddedLater() {
        let first = Offer.ID.toDo(UUID()), second = Offer.ID.toDo(UUID()), known = Offer.ID.habit(UUID())
        var stored = record(8, 9)
        stored.add(known, on: day(10))
        var record = DayRecord.unread
        #expect(record.isUnread)
        record.add(first, on: day(10))
        record.add(second, on: day(10))
        record.takeBack(second, on: day(10))
        record.takeBack(known, on: day(10))
        #expect(record.count(on: day(10)) == 1)
        record.read(stored)
        #expect(!record.isUnread)
        #expect(record.days == [day(8), day(9), day(10)])
        #expect(record.count(on: day(10)) == 1)
        record.takeBack(first, on: day(10))
        #expect(record.days == [day(8), day(9)])
    }
}

/// What counts, and what can be taken back.
@Suite struct FinishedThingsTests {
    private func agenda(toDos: String = "a\nb", habits: String = "Read", record: DayRecord = DayRecord()) -> Agenda {
        var agenda = Agenda(today: TodayState(), toDos: ToDoList(), habits: HabitList(), record: record, at: at(8), calendar: berlin)
        agenda.add(toDos, at: at(8), calendar: berlin)
        agenda.changeHabits(at: at(8), calendar: berlin) { $0.add(habits, on: day(10)) }
        return agenda
    }

    @Test func anythingMakesTheDayCount() {
        var idea = agenda(), toDo = idea, habit = idea
        idea.start(.idea(.dishes), at: at(9))
        #expect(idea.record.days == [])
        idea.finish(at: at(9), calendar: berlin)
        toDo.check(toDo.toDos.open[0].id, at: at(9), calendar: berlin)
        habit.checkHabit(habit.habits.items[0].id, on: day(10), at: at(9), calendar: berlin)
        for agenda in [idea, toDo, habit] {
            #expect(agenda.record.days == [day(10)])
            #expect(agenda.doneCount(at: at(12), calendar: berlin) == 1)
        }
    }

    @Test func takenBackOnTheSameDay() {
        var agenda = agenda()
        let a = agenda.toDos.open[0].id, read = agenda.habits.items[0].id
        agenda.check(a, at: at(9), calendar: berlin)
        agenda.checkHabit(read, on: day(10), at: at(9), calendar: berlin)
        agenda.uncheck(a, at: at(10), calendar: berlin)
        #expect(agenda.record.days == [day(10)])
        agenda.uncheckHabit(read, on: day(10), at: at(10), calendar: berlin)
        #expect(agenda.record.days == [])
        #expect(agenda.doneCount(at: at(12), calendar: berlin) == 0)
    }

    /// Yesterday stays what it was, also if someone opens the to-do again.
    @Test func reopeningItTomorrowTakesNothingBack() {
        var agenda = agenda()
        let a = agenda.toDos.open[0].id
        agenda.check(a, at: at(9), calendar: berlin)
        agenda.uncheck(a, at: at(9, day: 11), calendar: berlin)
        #expect(agenda.record.days == [day(10)])
        agenda.check(a, at: at(10, day: 11), calendar: berlin)
        #expect(agenda.record.days == [day(10), day(11)])
    }

    /// Done is done, whether it's still in the list or not.
    @Test func deletingTakesNothingBack() {
        var agenda = agenda()
        let a = agenda.toDos.open[0].id, read = agenda.habits.items[0].id
        agenda.check(a, at: at(9), calendar: berlin)
        agenda.checkHabit(read, on: day(10), at: at(9), calendar: berlin)
        agenda.changeToDos { $0.delete(a) }
        agenda.changeHabits(at: at(9), calendar: berlin) { $0.delete(read) }
        #expect(agenda.record.days == [day(10)])
        #expect(agenda.doneCount(at: at(12), calendar: berlin) == 2)
        agenda.changeHabits(at: at(9), calendar: berlin) { $0.undoDelete() }
        agenda.uncheckHabit(read, on: day(10), at: at(9), calendar: berlin)
        #expect(agenda.doneCount(at: at(12), calendar: berlin) == 1)
    }

    /// Checking something twice or something that doesn't exist is nothing new.
    @Test func onlyWhatWasOpenCounts() {
        var agenda = agenda()
        agenda.check(UUID(), at: at(9), calendar: berlin)
        agenda.checkHabit(UUID(), on: day(10), at: at(9), calendar: berlin)
        #expect(agenda.record.days == [])
        let a = agenda.toDos.open[0].id
        agenda.check(a, at: at(9), calendar: berlin)
        agenda.check(a, at: at(9, day: 11), calendar: berlin)
        #expect(agenda.record.days == [day(10)])
    }

    /// A habit of the evening belongs to that evening, and so does the day. Ideas and to-dos count when they're done.
    @Test func acrossMidnight() {
        var habit = agenda(), idea = habit
        habit.start(Offer(habit.habits.items[0]), at: at(23, 50))
        habit.finish(at: at(0, 10, day: 11), calendar: berlin)
        #expect(habit.record.days == [day(10)])
        #expect(habit.record.streak(on: day(11)).current == 1)
        idea.start(.idea(.dishes), at: at(23, 50))
        idea.finish(at: at(0, 10, day: 11), calendar: berlin)
        #expect(idea.record.days == [day(11)])
    }

    /// Flying to another time zone never loses a day, whichever way the clock goes.
    @Test func anotherTimeZone() {
        var honolulu = berlin
        honolulu.timeZone = TimeZone(identifier: "Pacific/Honolulu")!
        var agenda = agenda(record: record(8, 9))
        agenda.check(agenda.toDos.open[0].id, at: at(9), calendar: berlin)
        // It's still the evening of the 9th there.
        #expect(agenda.record.streak(on: DayKey(at(9), calendar: honolulu)).current == 2)
        agenda.check(agenda.toDos.open[0].id, at: at(9), calendar: honolulu)
        #expect(agenda.record.days == [day(8), day(9), day(10)])
        #expect(agenda.record.streak(on: day(10)).current == 3)
    }

    // MARK: After the update

    /// Nobody starts from nothing who finished something before there was a streak.
    @Test func earlierDaysComeFromWhatIsStillThere() {
        var list = ToDoList()
        list.add("a\nb\nc\nd", at: at(8, day: 5))
        for (toDo, done) in zip(list.open, [8, 9, 10]) { list.check(toDo.id, at: at(12, day: done)) }
        var today = TodayState()
        today.start(.idea(.dishes), at: at(13))
        today.finish(at: at(13), calendar: berlin)
        var agenda = Agenda(today: today, toDos: list, habits: HabitList(), record: DayRecord(), at: at(14), calendar: berlin)
        #expect(agenda.record.days == [day(8), day(9), day(10)])
        // Just as many as before the update, and today's can still be taken back.
        #expect(agenda.doneCount(at: at(14), calendar: berlin) == 2)
        agenda.uncheck(list.done[0].id, at: at(14), calendar: berlin)
        #expect(agenda.doneCount(at: at(14), calendar: berlin) == 1)

        // Only once: what someone takes back later doesn't return.
        let before = agenda.record
        agenda.reload(today: TodayState(), toDos: list, habits: HabitList(), record: before, at: at(15), calendar: berlin)
        #expect(agenda.record == before)
    }

    /// The privacy policy says so: what it was is forgotten, also by whoever finishes nothing more.
    @Test func openingTheAppForgetsWhatItWas() throws {
        func opened(on day: Int) -> DayRecord {
            Agenda(
                today: TodayState(), toDos: ToDoList(), habits: HabitList(), record: record(8), at: at(9, day: day), calendar: berlin
            ).record
        }
        #expect(opened(on: 9).count(on: day(8)) == 1)
        #expect(opened(on: 10).count(on: day(8)) == 0)
        #expect(opened(on: 10).days == [day(8)])
        #expect(try !String(decoding: JSONEncoder().encode(opened(on: 10)), as: UTF8.self).contains("idea"))
    }

    /// Before the first unlock, the list or the record may be missing. What is unknown must not count as read.
    @Test func earlierDaysWaitForTheList() {
        var list = ToDoList()
        list.add("a", at: at(8, day: 5))
        list.check(list.open[0].id, at: at(12, day: 9))
        func start(_ list: ToDoList, _ record: DayRecord) -> Agenda {
            Agenda(today: TodayState(), toDos: list, habits: HabitList(), record: record, at: at(14), calendar: berlin)
        }
        var agenda = start(.unread, DayRecord())
        #expect(agenda.record.days == [])
        agenda.reload(today: TodayState(), toDos: list, habits: HabitList(), record: agenda.record, at: at(14), calendar: berlin)
        #expect(agenda.record.days == [day(9)])

        // A record that can't be read may know them already, by the days of another time zone.
        agenda = start(list, .unread)
        #expect(agenda.record == .unread)
        var record = agenda.record
        record.read(DayRecord())
        agenda.reload(today: TodayState(), toDos: list, habits: HabitList(), record: record, at: at(14), calendar: berlin)
        #expect(agenda.record.days == [day(9)])
    }

    /// Checked off from the shield's copy, before the list could be read.
    @Test func whatIsCheckedUnreadCountsOnce() {
        let last = agenda(), a = last.toDos.open[0].id, read = last.habits.items[0].id
        var agenda = Agenda(today: last.today, toDos: .unread, habits: .unread, record: .unread, at: at(9), calendar: berlin)
        agenda.check(a, at: at(9), calendar: berlin)
        agenda.checkHabit(read, on: day(10), at: at(9), calendar: berlin)
        #expect(agenda.doneCount(at: at(9), calendar: berlin) == 2)
        var toDos = agenda.toDos, habits = agenda.habits, record = agenda.record
        toDos.putFirst(last.toDos.items)
        habits.putFirst(last.habits.items)
        record.read(DayRecord())
        agenda.reload(today: agenda.today, toDos: toDos, habits: habits, record: record, at: at(9), calendar: berlin)
        #expect(agenda.doneCount(at: at(9), calendar: berlin) == 2)
        #expect(agenda.record.days == [day(10)])
    }
}
