import AufblickCore
import Foundation

/// Files of their own for what the user has made, apart from the to-dos. A problem with one of them never touches the others.
enum UserFile: String, CaseIterable {
    case habits = "Habits"
    case days = "Days"

    /// Lies in the app group like the to-dos, so that a widget can read it later without anything having to move.
    ///
    /// - Parameter prefix: For UI tests, which use files of their own.
    func url(prefix: String = "") -> URL? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: AppGroup.identifier)?
            .appending(path: "\(prefix)\(rawValue).json")
    }

    func storage<Value: Codable>(empty: Value, prefix: String = "") -> Storage<Value> {
        // Without the app group, nothing can be read, which isn't the same as an empty list.
        guard let url = url(prefix: prefix) else {
            return Storage(load: { throw CocoaError(.fileReadNoPermission) }, save: { _ in throw CocoaError(.fileWriteNoPermission) })
        }
        return .file(at: url, empty: empty)
    }
}
