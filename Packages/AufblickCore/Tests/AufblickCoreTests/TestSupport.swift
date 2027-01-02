import Foundation
@testable import AufblickCore

private let berlin: Calendar = {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "Europe/Berlin")!
    return calendar
}()

/// For tests that don't care about habits or days.
extension Agenda {
    init(today: TodayState, toDos: ToDoList) {
        self.init(today: today, toDos: toDos, habits: HabitList(), at: .now, calendar: berlin)
    }

    mutating func reload(today: TodayState, toDos: ToDoList) {
        reload(today: today, toDos: toDos, habits: habits, at: .now, calendar: berlin)
    }

    init(today: TodayState, toDos: ToDoList, habits: HabitList, at now: Date, calendar: Calendar) {
        self.init(today: today, toDos: toDos, habits: habits, record: DayRecord(), at: now, calendar: calendar)
    }

    mutating func reload(today: TodayState, toDos: ToDoList, habits: HabitList, at now: Date, calendar: Calendar) {
        reload(today: today, toDos: toDos, habits: habits, record: record, at: now, calendar: calendar)
    }

    /// For tests in which it doesn't matter when it was chosen.
    mutating func planForAfterwards(_ offer: Offer?, from end: Date) { planForAfterwards(offer, from: end, at: end) }

    mutating func check(_ id: ToDo.ID, at now: Date) { check(id, at: now, calendar: berlin) }
    mutating func uncheck(_ id: ToDo.ID) { uncheck(id, at: .now, calendar: berlin) }
}
