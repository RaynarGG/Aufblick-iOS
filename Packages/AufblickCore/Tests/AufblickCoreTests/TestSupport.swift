import Foundation
@testable import AufblickCore

/// For tests that don't care about habits.
extension Agenda {
    init(today: TodayState, toDos: ToDoList) {
        self.init(today: today, toDos: toDos, habits: HabitList(), at: .now, calendar: .current)
    }

    mutating func reload(today: TodayState, toDos: ToDoList) {
        reload(today: today, toDos: toDos, habits: habits, at: .now, calendar: .current)
    }
}
