import Foundation

/// Where something the user made is kept. Previews and UI tests bring their own.
public struct Storage<Value> {
    public let load: () throws -> Value
    public let save: (Value) throws -> Void

    public init(load: @escaping () throws -> Value, save: @escaping (Value) throws -> Void) {
        self.load = load
        self.save = save
    }
}

extension Storage where Value: Codable {
    /// A file of its own, so that a problem with it never touches anything else.
    ///
    /// Only a file that doesn't exist is an empty one. Before the first unlock after a restart, iOS shows that a file is there
    /// but doesn't let anyone read it. Then, or if it's damaged, loading fails, and nobody may write over it.
    public static func file(at url: URL, empty: Value) -> Storage {
        Storage {
            do {
                return try JSONDecoder().decode(Value.self, from: Data(contentsOf: url))
            } catch let error as CocoaError where error.code == .fileReadNoSuchFile {
                return empty
            }
        } save: {
            try JSONEncoder().encode($0).write(to: url, options: .atomic)
        }
    }
}
