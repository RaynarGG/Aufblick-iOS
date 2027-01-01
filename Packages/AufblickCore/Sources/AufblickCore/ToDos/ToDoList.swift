import Foundation

/// One line the user wrote down.
public struct ToDo: Identifiable, Hashable, Sendable {
    public let id: UUID
    public fileprivate(set) var text: String
    /// The user's own order. Finished to-dos keep theirs, so reopening puts them back in their place.
    public fileprivate(set) var position: Int
    public let createdAt: Date
    /// `nil` while it's open.
    public fileprivate(set) var doneAt: Date?

    public init(id: UUID = UUID(), text: String, position: Int, createdAt: Date, doneAt: Date? = nil) {
        self.id = id
        self.text = text
        self.position = position
        self.createdAt = createdAt
        self.doneAt = doneAt
    }

    public var isDone: Bool { doneAt != nil }

    fileprivate func moved(by offset: Int) -> ToDo {
        var moved = self
        moved.position += offset
        return moved
    }
}

/// The user's own list. It never empties itself overnight: open to-dos stay, finished ones move down.
public struct ToDoList: Equatable, Sendable {
    /// Everything that has to be stored, in the user's order.
    public private(set) var items: [ToDo] = []
    /// Deleted ones that can still come back, the latest last. Not stored.
    private var deleted: [ToDo] = []
    /// The stored to-dos can't be read yet, so an unknown one isn't gone. `putFirst` ends that.
    public private(set) var isUnread = false
    /// Checked off without having been read, and when. They're done as soon as they are.
    private var doneUnread: [ToDo.ID: Date] = [:]

    /// For a list that can't be opened yet. It takes what is written meanwhile.
    public static var unread: ToDoList {
        var list = ToDoList()
        list.isUnread = true
        return list
    }

    public init(items: [ToDo] = []) {
        self.items = items
        sort()
    }

    public var open: [ToDo] { items.filter { !$0.isDone } }

    /// The latest success comes first.
    public var done: [ToDo] {
        items.filter(\.isDone).sorted { ($0.doneAt ?? .distantPast) > ($1.doneAt ?? .distantPast) }
    }

    public func doneCount(at now: Date, calendar: Calendar) -> Int {
        let today = DayKey(now, calendar: calendar)
        return (items.compactMap(\.doneAt) + doneUnread.values).count { DayKey($0, calendar: calendar) == today }
    }

    /// Whether there is nothing to see. Copied text often brings along characters that nobody sees.
    public static func isBlank(_ text: some StringProtocol) -> Bool {
        text.unicodeScalars.allSatisfy { $0.properties.isWhitespace || $0.properties.isDefaultIgnorableCodePoint }
    }

    /// Adds one to-do per line at the bottom, so a pasted list stays a list.
    public mutating func add(_ text: String, at now: Date) {
        for line in Self.lines(of: text) {
            items.append(ToDo(text: line, position: nextPosition, createdAt: now))
        }
    }

    /// Ignores blank text, so clearing it by accident can't wipe the to-do.
    public mutating func rename(_ id: ToDo.ID, to text: String) {
        let text = Self.lines(of: text).joined(separator: " ")
        guard !text.isEmpty else { return }
        change(id) { $0.text = text }
    }

    public mutating func check(_ id: ToDo.ID, at now: Date) {
        if couldStillAppear(id) { doneUnread[id] = now }
        change(id) { $0.doneAt = $0.doneAt ?? now }
    }

    public mutating func uncheck(_ id: ToDo.ID) {
        change(id) { $0.doneAt = nil }
    }

    /// For a list that couldn't be read at first: puts the stored to-dos above what was written meanwhile.
    /// They stay exactly as they are, except for those that were checked off without having been read.
    public mutating func putFirst(_ stored: [ToDo]) {
        let written = self
        self = ToDoList(items: stored)
        let offset = nextPosition
        items += written.items.map { $0.moved(by: offset) }
        deleted = written.deleted.map { $0.moved(by: offset) }
        for (id, date) in written.doneUnread { check(id, at: date) }
    }

    /// Whether this one may be in the stored list, which can't be read yet.
    func couldStillAppear(_ id: ToDo.ID) -> Bool {
        isUnread && doneUnread[id] == nil && !items.contains { $0.id == id } && !canBringBack(id)
    }

    // MARK: Deleting

    public var canUndoDelete: Bool { !deleted.isEmpty }

    /// Whether this one was deleted and can still come back.
    func canBringBack(_ id: ToDo.ID) -> Bool { deleted.contains { $0.id == id } }

    public mutating func delete(_ id: ToDo.ID) {
        guard let index = items.firstIndex(where: { $0.id == id }) else { return }
        deleted.append(items.remove(at: index))
    }

    /// Brings back the one that was deleted last.
    public mutating func undoDelete() {
        guard let last = deleted.popLast() else { return }
        items.append(last)
        sort()
    }

    public mutating func forgetDeleted() {
        deleted = []
    }

    // MARK: Order

    /// Where an open to-do stands, counted from 1. `nil` if it isn't open.
    public func place(of id: ToDo.ID) -> Int? {
        open.firstIndex { $0.id == id }.map { $0 + 1 }
    }

    /// Moves an open to-do up (negative) or down.
    public mutating func move(_ id: ToDo.ID, by steps: Int) {
        guard let index = open.firstIndex(where: { $0.id == id }) else { return }
        move(from: index, to: index + steps)
    }

    /// For SwiftUI's `onMove`, which counts the target before the row is taken out.
    public mutating func move(fromOffsets offsets: IndexSet, toOffset target: Int) {
        guard let index = offsets.first else { return }
        move(from: index, to: target > index ? target - 1 : target)
    }

    /// Moves an open to-do so that it ends up exactly at `target`. A drag that ends outside or where it
    /// started changes nothing.
    mutating func move(from index: Int, to target: Int) {
        var order = open.map(\.id)
        guard index != target, order.indices.contains(index), order.indices.contains(target) else { return }
        order.insert(order.remove(at: index), at: target)
        // The open ones share out their places, so finished ones keep theirs. Numbering all of them again
        // separates two that got the same position, which an undone deletion can lead to.
        var moved = order.compactMap { id in items.first { $0.id == id } }[...]
        items = items.map { $0.isDone ? $0 : moved.removeFirst() }
        for index in items.indices { items[index].position = index }
    }

    private var nextPosition: Int { (items.last?.position ?? -1) + 1 }

    /// Every line that has something to say. Habits are written the same way.
    static func lines(of text: String) -> [String] {
        text.split(whereSeparator: \.isNewline).filter { !isBlank($0) }.map { $0.trimmingCharacters(in: .whitespaces) }
    }

    private mutating func change(_ id: ToDo.ID, _ update: (inout ToDo) -> Void) {
        guard let index = items.firstIndex(where: { $0.id == id }) else { return }
        update(&items[index])
    }

    private mutating func sort() {
        // Pasted to-dos share their time, so the id has the last word. Otherwise a restart could swap them.
        items.sort { ($0.position, $0.createdAt, $0.id.uuidString) < ($1.position, $1.createdAt, $1.id.uuidString) }
    }
}
