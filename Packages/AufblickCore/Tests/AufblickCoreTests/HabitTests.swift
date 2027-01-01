import Foundation
import Testing
@testable import AufblickCore

private func day(_ day: Int, month: Int = 1, year: Int = 2027) -> DayKey {
    DayKey(value: String(format: "%04d-%02d-%02d", year, month, day))
}

private func list(_ texts: String..., on start: DayKey = day(4)) -> HabitList {
    var list = HabitList()
    for text in texts { list.add(text, on: start) }
    return list
}

private extension HabitList {
    var texts: [String] { items.map(\.text) }
    func id(_ text: String) -> Habit.ID { items.first { $0.text == text }!.id }
    subscript(_ text: String) -> Habit { items.first { $0.text == text }! }
    mutating func check(_ text: String, on days: ClosedRange<Int>) { for number in days { check(id(text), on: day(number)) } }
}

private let workdays: Set<Weekday> = [.monday, .tuesday, .wednesday, .thursday, .friday]

/// January 4, 2027 is a Monday.
@Suite struct DayArithmeticTests {
    @Test func everyDayFollowsTheOneBefore() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        var date = Date(timeIntervalSince1970: 0)
        for number in 0..<30_000 {
            let key = DayKey(date, calendar: calendar)
            #expect(key.number == number && DayKey(number: number) == key)
            #expect(key.weekday?.rawValue == calendar.component(.weekday, from: date))
            date += 86_400
        }
    }

    @Test(arguments: ["", "later", "2027-02-30", "2027-13-01", "2027-1-1", "2027-01-01-01"]) func whatIsNoDayHasNoNumber(value: String) {
        #expect(DayKey(value: value).number == nil)
        #expect(DayKey(value: value).weekday == nil)
    }
}

@Suite struct HabitListTests {
    @Test func oneHabitPerLineForEveryDay() {
        var habits = list("  Read \n\n Walk ")
        #expect(habits.texts == ["Read", "Walk"])
        #expect(habits["Read"].weekdays == Set(Weekday.allCases))
        habits.add(" \n ", on: day(4))
        #expect(habits.items.count == 2)
    }

    @Test func renamingNeverEmptiesIt() {
        var habits = list("Read")
        habits.rename(habits.id("Read"), to: " Read \n more ")
        #expect(habits.texts == ["Read more"])
        habits.rename(habits.id("Read more"), to: "  ")
        #expect(habits.texts == ["Read more"])
    }

    @Test func startsAgainTheNextDay() {
        var habits = list("Read")
        let id = habits.id("Read")
        habits.check(id, on: day(4))
        habits.check(id, on: day(4))
        #expect(habits["Read"].isDone(on: day(4)))
        #expect(!habits["Read"].isDone(on: day(5)))
        habits.uncheck(id, on: day(5))
        #expect(habits["Read"].isDone(on: day(4)))
        habits.uncheck(id, on: day(4))
        #expect(!habits["Read"].isDone(on: day(4)))
    }

    @Test func todayAndOtherDays() {
        var habits = list("Read", "Run", "Swim")
        habits.setWeekdays([.monday, .thursday], of: habits.id("Run"), from: day(4))
        #expect(habits.meant(for: day(4)).map(\.text) == ["Read", "Run", "Swim"])
        #expect(habits.meant(for: day(5)).map(\.text) == ["Read", "Swim"])
        #expect(habits.notMeant(for: day(5)).map(\.text) == ["Run"])
    }

    /// A habit without a day would never come up again.
    @Test func atLeastOneDayStays() {
        var habits = list("Read")
        habits.setWeekdays([.sunday], of: habits.id("Read"), from: day(4))
        habits.setWeekdays([], of: habits.id("Read"), from: day(4))
        #expect(habits["Read"].weekdays == [.sunday])
    }

    // MARK: Deleting

    @Test func undoingBringsBackEverythingInItsPlace() {
        var habits = list("a", "b", "c")
        habits.check("b", on: 4...5)
        let before = habits.items
        for text in ["b", "a", "c"] { habits.delete(habits.id(text)) }
        #expect(habits.items.isEmpty && habits.canUndoDelete)
        for _ in 0..<3 { habits.undoDelete() }
        #expect(habits.items == before)
        #expect(!habits.canUndoDelete)
        habits.undoDelete()
        #expect(habits.items == before)
    }

    @Test func forgottenOnesStayAway() {
        var habits = list("a", "b")
        habits.delete(habits.id("a"))
        habits.forgetDeleted()
        habits.undoDelete()
        #expect(habits.texts == ["b"])
    }

    // MARK: Order

    /// Today's habits stand in one section, the others in the next one. Moving within one leaves the other alone.
    @Test func movingWithinASection() {
        var habits = list("a", "x", "b", "y", "c")
        for text in ["x", "y"] { habits.setWeekdays([.sunday], of: habits.id(text), from: day(4)) }
        let shown = habits.meant(for: day(4)).map(\.id)
        habits.move(fromOffsets: [0], toOffset: 3, among: shown)
        #expect(habits.texts == ["b", "x", "c", "y", "a"])
        habits.move(habits.id("a"), by: -1, among: habits.meant(for: day(4)).map(\.id))
        #expect(habits.texts == ["b", "x", "a", "y", "c"])
        let before = habits
        habits.move(habits.id("b"), by: -1, among: shown)
        habits.move(fromOffsets: [7], toOffset: 0, among: shown)
        habits.move(habits.id("x"), by: 1, among: shown)
        #expect(habits == before)
    }

    // MARK: A list that can't be read yet

    @Test func whatWasWrittenMeanwhileComesAfterwards() {
        let stored = list("a", "b").items
        var habits = HabitList.unread
        #expect(habits.isUnread)
        habits.add("new", on: day(5))
        habits.check(stored[0].id, on: day(5))
        habits.putFirst(stored)
        #expect(!habits.isUnread)
        #expect(habits.texts == ["a", "b", "new"])
        #expect(habits["a"].isDone(on: day(5)))
        #expect(!habits["b"].isDone(on: day(5)))
    }
}

@Suite struct HabitStreakTests {
    @Test func countsUpToTodayAndAnOpenTodayDoesNotEndIt() {
        var habits = list("Read")
        #expect(habits["Read"].streak(on: day(4)) == 0)
        habits.check("Read", on: 4...6)
        #expect(habits["Read"].streak(on: day(6)) == 3)
        #expect(habits["Read"].streak(on: day(7)) == 3)
        #expect(habits["Read"].streak(on: day(8)) == 0)
    }

    /// Only the days it's meant for can be missed. Done on another one, it counts.
    @Test func otherDaysDoNotEndIt() {
        var habits = list("Run")
        habits.setWeekdays(workdays, of: habits.id("Run"), from: day(4))
        habits.check("Run", on: 4...8)
        #expect(habits["Run"].streak(on: day(11)) == 5)
        habits.check("Run", on: 10...11)
        #expect(habits["Run"].streak(on: day(11)) == 7)
        #expect(habits["Run"].streak(on: day(13)) == 0)
    }

    /// Someone did it on Mondays only and now wants it every day, or the other way round.
    @Test func otherWeekdaysNeverMakePastDaysLookMissed() {
        var habits = list("Run")
        let id = habits.id("Run")
        habits.setWeekdays([.monday], of: id, from: day(4))
        habits.check("Run", on: 4...4)
        habits.check("Run", on: 11...11)
        habits.setWeekdays(Set(Weekday.allCases), of: id, from: day(12))
        #expect(habits["Run"].streak(on: day(12)) == 2)
        for number in 5...10 { #expect(habits["Run"].state(of: day(number), today: day(12)) == .rest) }
        // A slip with the weekdays changes nothing either.
        habits.setWeekdays([.friday], of: id, from: day(12))
        habits.setWeekdays(Set(Weekday.allCases), of: id, from: day(12))
        #expect(habits["Run"].streak(on: day(12)) == 2)
        #expect(habits["Run"].state(of: day(12), today: day(12)) == .open)
        // What was missed earlier isn't hidden by it, or a habit could be made to look perfect.
        #expect(habits["Run"].state(of: day(13), today: day(14)) == .open)
    }

    /// A clock that was ahead left days behind that are still to come.
    @Test func aClockThatWasSetBack() {
        var habits = list("Read", on: day(9))
        habits.check("Read", on: 9...10)
        habits.setWeekdays([.monday], of: habits.id("Read"), from: day(10))
        #expect(habits["Read"].streak(on: day(5)) == 0)
        habits.check("Read", on: 5...5)
        #expect(habits["Read"].streak(on: day(5)) == 1)
        #expect(habits["Read"].state(of: day(9), today: day(5)) == .ahead)
        #expect(habits["Read"].state(of: day(4), today: day(5)) == .before)
        // What someone chose last counts now.
        #expect(habits.meant(for: day(4)).count == 1 && habits.meant(for: day(5)).isEmpty)
    }

    @Test func aLongOneIsCountedCompletely() {
        var habits = list("Read", on: DayKey(number: 20_000))
        for number in 20_000...21_000 { habits.check(habits.id("Read"), on: DayKey(number: number)) }
        #expect(habits["Read"].streak(on: DayKey(number: 21_000)) == 1001)
    }
}

@Suite struct HabitCalendarTests {
    @Test func everyStateOfADay() {
        var habits = list("Run", on: day(5))
        habits.setWeekdays(workdays, of: habits.id("Run"), from: day(5))
        habits.check("Run", on: 6...6)
        let states = [4: DayState.before, 5: .open, 6: .done, 9: .rest, 10: .rest, 11: .open, 12: .ahead]
        for (number, state) in states { #expect(habits["Run"].state(of: day(number), today: day(11)) == state, "\(number)") }
    }

    @Test(arguments: [(Weekday.monday, 4), (.sunday, 5), (.saturday, 6)]) func theMonthInWeeks(first: Weekday, empty: Int) {
        let weeks = Month(of: day(17)).weeks(startingOn: first)
        #expect(weeks.allSatisfy { $0.count == 7 })
        #expect(weeks[0].prefix { $0 == nil }.count == empty)
        #expect(weeks.joined().compactMap(\.self) == (1...31).map { day($0) })
        #expect(Month(of: day(17)).weeks(startingOn: first).joined().compactMap { $0 }.allSatisfy { $0.weekday != nil })
    }

    @Test func months() {
        #expect(Month(of: day(1, month: 12, year: 2026)).next == Month(of: day(31)))
        #expect(Month(of: day(31)).previous == Month(of: day(1, month: 12, year: 2026)))
        #expect(Month(of: day(1, month: 2, year: 2028)).days.count == 29)
        #expect(Month(of: day(1, month: 12, year: 2026)) < Month(of: day(1)))
    }

    /// Only back to where there is something to see.
    @Test func pagingEndsWhereTheHabitBegan() {
        var habits = list("Read", on: day(20, month: 11, year: 2026))
        #expect(habits["Read"].months(until: day(4)).lowerBound == Month(of: day(1, month: 11, year: 2026)))
        #expect(habits["Read"].months(until: day(4)).upperBound == Month(of: day(1)))
        habits.check(habits.id("Read"), on: day(31, month: 10, year: 2026))
        #expect(habits["Read"].months(until: day(4)).lowerBound == Month(of: day(1, month: 10, year: 2026)))
        // The clock was set back to before it began.
        #expect(habits["Read"].months(until: day(1, month: 9, year: 2026)).count == 1)
    }

    @Test func doneInAMonth() {
        var habits = list("Read")
        habits.check("Read", on: 4...6)
        habits.check(habits.id("Read"), on: day(1, month: 2))
        #expect(habits["Read"].doneCount(in: Month(of: day(1)), until: day(5)) == 2)
        #expect(habits["Read"].doneCount(in: Month(of: day(1)), until: day(28, month: 2)) == 3)
    }
}

/// A file of its own, so that a problem with it never touches the to-dos.
@Suite struct HabitFileTests {
    private let file = FileManager.default.temporaryDirectory.appending(path: "habits-\(UUID().uuidString).json")
    private var storage: Storage<HabitList> { .file(at: file, empty: HabitList()) }

    @Test func noFileIsAnEmptyListAndNothingIsWritten() throws {
        #expect(try storage.load() == HabitList())
        #expect(!FileManager.default.fileExists(atPath: file.path))
    }

    @Test func survivesBeingStored() throws {
        defer { try? FileManager.default.removeItem(at: file) }
        var habits = list("Read", "Run")
        habits.setWeekdays([.monday], of: habits.id("Run"), from: day(5))
        habits.check("Read", on: 4...6)
        try storage.save(habits)
        #expect(try storage.load() == habits)
        // Someone who deletes one doesn't leave it behind in the file.
        habits.delete(habits.id("Read"))
        try storage.save(habits)
        #expect(try !String(contentsOf: file, encoding: .utf8).contains("Read"))
    }

    /// Or the next change would write an empty list over everything.
    @Test(arguments: ["", "{}", "no json", #"{"habits":[{"id":"x"}]}"#]) func whatCannotBeReadIsNotEmpty(content: String) throws {
        defer { try? FileManager.default.removeItem(at: file) }
        try Data(content.utf8).write(to: file)
        #expect(throws: (any Error).self) { try storage.load() }
    }

    @Test func aFolderInItsPlaceIsNotEmptyEither() throws {
        defer { try? FileManager.default.removeItem(at: file) }
        try FileManager.default.createDirectory(at: file, withIntermediateDirectories: false)
        #expect(throws: (any Error).self) { try storage.load() }
    }

    /// Exactly what 1.2.0 writes, and what a later version may add.
    @Test func readsWhatIsStored() throws {
        defer { try? FileManager.default.removeItem(at: file) }
        try Data("""
            {"habits":[{"id":"E3FB1FC1-10E2-4CA2-A1C4-6A00F7EFBD5A","text":"Run","start":"2027-01-04","color":"blue",\
            "schedules":[{"from":"2027-01-04","weekdays":[2,5,9]},{"from":"2027-01-12","weekdays":[42]}],\
            "done":["2027-01-04","someday"]}],"order":"mine"}
            """.utf8).write(to: file)
        let habit = try #require(try storage.load().items.first)
        #expect(habit.text == "Run")
        #expect(habit.isDone(on: day(4)))
        #expect(habit.state(of: day(5), today: day(13)) == .rest)
        // Days that nobody knows would mean never, so it's every day.
        #expect(habit.weekdays == Set(Weekday.allCases))
        #expect(habit.streak(on: day(4)) == 1)
    }
}
