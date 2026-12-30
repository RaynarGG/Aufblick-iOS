import AufblickCore
import Foundation
import SwiftData

/// How a to-do is stored. The rules work on the plain `ToDo` instead, so they can be tested without a Mac.
/// Every property needs a default value, or a later version couldn't add iCloud without a migration.
@Model
final class ToDoItem {
    var id: UUID = UUID()
    var text: String = ""
    var position: Int = 0
    var createdAt: Date = Date.now
    var doneAt: Date?

    init(id: UUID) {
        self.id = id
    }

    var toDo: ToDo {
        get { ToDo(id: id, text: text, position: position, createdAt: createdAt, doneAt: doneAt) }
        set {
            text = newValue.text
            position = newValue.position
            createdAt = newValue.createdAt
            doneAt = newValue.doneAt
        }
    }
}

/// Where the list is kept. Previews and UI tests bring their own.
protocol ToDoStorage {
    func load() throws -> [ToDo]
    /// Stores exactly these to-dos.
    func save(_ toDos: [ToDo]) throws
}

/// Keeps the user's list on this iPhone.
struct ToDoStore: ToDoStorage {
    private let container: ModelContainer

    init(_ configuration: ModelConfiguration) throws {
        container = try ModelContainer(for: ToDoItem.self, configurations: configuration)
    }

    /// Lies in the app group, so that a widget can read the list later without anything having to move.
    static func file(named name: String = "ToDos") -> URL? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: AppGroup.identifier)?
            .appending(path: "\(name).store")
    }

    /// `nil` if the file can't be opened. It stays untouched then.
    static func onDisk(named name: String = "ToDos") -> ToDoStore? {
        guard let file = file(named: name) else { return nil }
        return try? ToDoStore(ModelConfiguration(url: file, cloudKitDatabase: .none))
    }

    func load() throws -> [ToDo] {
        try container.mainContext.fetch(FetchDescriptor<ToDoItem>()).map(\.toDo)
    }

    /// Touches only what has changed.
    func save(_ toDos: [ToDo]) throws {
        let context = container.mainContext
        var stored: [UUID: ToDoItem] = [:]
        for item in try context.fetch(FetchDescriptor<ToDoItem>()) { stored[item.id] = item }
        for toDo in toDos {
            if let item = stored.removeValue(forKey: toDo.id) {
                if item.toDo != toDo { item.toDo = toDo }
            } else {
                let item = ToDoItem(id: toDo.id)
                item.toDo = toDo
                context.insert(item)
            }
        }
        for item in stored.values { context.delete(item) }
        try context.save()
    }
}
