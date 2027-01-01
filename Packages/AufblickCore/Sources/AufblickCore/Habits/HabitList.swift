import Foundation

/// The user's own habits, in their order. Everything that is stored about them.
public struct HabitList: Equatable, Sendable {
    private struct Deleted: Equatable {
        let habit: Habit
        let index: Int
    }

    public private(set) var items: [Habit] = []
    /// Can still come back, the latest last. Not stored.
    private var deleted: [Deleted] = []
    /// The stored habits can't be read yet, so an unknown one isn't gone. `putFirst` ends that.
    public private(set) var isUnread = false
    /// Checked off without having been read. They're done as soon as they are.
    private var doneUnread: [Habit.ID: Set<DayKey>] = [:]

    public init() {}

    /// For habits that can't be read yet. It takes what is written meanwhile.
    public static var unread: HabitList {
        var list = HabitList()
        list.isUnread = true
        return list
    }

    public subscript(id: Habit.ID) -> Habit? { items.first { $0.id == id } }

    /// Done or not: what is finished stays where it is until the day is over.
    public func meant(for day: DayKey) -> [Habit] { items.filter { $0.isMeant(for: day) } }
    public func notMeant(for day: DayKey) -> [Habit] { items.filter { !$0.isMeant(for: day) } }

    /// One habit per line, for every day.
    public mutating func add(_ text: String, on today: DayKey) {
        items += ToDoList.lines(of: text).map { Habit(text: $0, start: today) }
    }

    /// Ignores blank text, so clearing it by accident can't wipe the habit.
    public mutating func rename(_ id: Habit.ID, to text: String) {
        let text = ToDoList.lines(of: text).joined(separator: " ")
        guard !text.isEmpty else { return }
        change(id) { $0.text = text }
    }

    /// At least one day stays, or the habit would never come up again.
    public mutating func setWeekdays(_ weekdays: Set<Weekday>, of id: Habit.ID, from today: DayKey) {
        change(id) { $0.setWeekdays(weekdays, from: today) }
    }

    public mutating func check(_ id: Habit.ID, on day: DayKey) {
        if couldStillAppear(id) { doneUnread[id, default: []].insert(day) }
        change(id) { $0.check(on: day) }
    }

    public mutating func uncheck(_ id: Habit.ID, on day: DayKey) {
        change(id) { $0.uncheck(on: day) }
    }

    /// For habits that couldn't be read at first: puts the stored ones above what was written meanwhile.
    public mutating func putFirst(_ stored: [Habit]) {
        let written = self
        self = HabitList()
        items = stored + written.items
        deleted = written.deleted.map { Deleted(habit: $0.habit, index: $0.index + stored.count) }
        for (id, days) in written.doneUnread { for day in days { check(id, on: day) } }
    }

    /// Whether this one may be among the stored habits, which can't be read yet.
    func couldStillAppear(_ id: Habit.ID) -> Bool { isUnread && self[id] == nil && !canBringBack(id) }

    func doneUnread(_ id: Habit.ID) -> Set<DayKey> { doneUnread[id] ?? [] }

    // MARK: Deleting

    public var canUndoDelete: Bool { !deleted.isEmpty }

    /// Whether this one was deleted and can still come back.
    func canBringBack(_ id: Habit.ID) -> Bool { deleted.contains { $0.habit.id == id } }

    public mutating func delete(_ id: Habit.ID) {
        guard let index = items.firstIndex(where: { $0.id == id }) else { return }
        deleted.append(Deleted(habit: items.remove(at: index), index: index))
    }

    /// Brings back the one that was deleted last, with every day it was done.
    public mutating func undoDelete() {
        guard let last = deleted.popLast() else { return }
        items.insert(last.habit, at: min(last.index, items.count))
    }

    public mutating func forgetDeleted() { deleted = [] }

    // MARK: Order

    /// Moves a habit up (negative) or down among those that are shown together.
    public mutating func move(_ id: Habit.ID, by steps: Int, among shown: [Habit.ID]) {
        guard let index = shown.firstIndex(of: id) else { return }
        move(from: index, to: index + steps, among: shown)
    }

    /// For SwiftUI's `onMove`, which counts the target before the row is taken out.
    public mutating func move(fromOffsets offsets: IndexSet, toOffset target: Int, among shown: [Habit.ID]) {
        guard let index = offsets.first else { return }
        move(from: index, to: target > index ? target - 1 : target, among: shown)
    }

    /// Those that are shown share out their places, so all others keep theirs.
    private mutating func move(from index: Int, to target: Int, among shown: [Habit.ID]) {
        guard index != target, shown.indices.contains(index), shown.indices.contains(target) else { return }
        var order = shown
        order.insert(order.remove(at: index), at: target)
        var moved = order.compactMap { self[$0] }[...]
        let places = items.indices.filter { shown.contains(items[$0].id) }
        for place in places { items[place] = moved.removeFirst() }
    }

    private mutating func change(_ id: Habit.ID, _ update: (inout Habit) -> Void) {
        guard let index = items.firstIndex(where: { $0.id == id }) else { return }
        update(&items[index])
    }
}

/// Only the habits themselves. What was deleted is gone once it's stored.
extension HabitList: Codable {
    private enum CodingKeys: CodingKey { case habits }

    public init(from decoder: any Decoder) throws {
        items = try decoder.container(keyedBy: CodingKeys.self).decode([Habit].self, forKey: .habits)
    }

    public func encode(to encoder: any Encoder) throws {
        var values = encoder.container(keyedBy: CodingKeys.self)
        try values.encode(items, forKey: .habits)
    }
}
