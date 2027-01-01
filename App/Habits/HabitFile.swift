import AufblickCore
import Foundation

/// Where the habits are kept. One file with all of them, because each carries its own past along.
enum HabitFile {
    /// Lies in the app group like the to-dos, so that a widget can read it later without anything having to move.
    static func url(named name: String = "Habits") -> URL? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: AppGroup.identifier)?
            .appending(path: "\(name).json")
    }

    static func storage(named name: String = "Habits") -> Storage<HabitList> {
        // Without the app group, nothing can be read, which isn't the same as an empty list.
        guard let url = url(named: name) else {
            return Storage(load: { throw CocoaError(.fileReadNoPermission) }, save: { _ in throw CocoaError(.fileWriteNoPermission) })
        }
        return .file(at: url, empty: HabitList())
    }
}
