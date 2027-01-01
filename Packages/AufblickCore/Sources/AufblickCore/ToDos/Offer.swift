import Foundation

/// Something to do instead of opening an app, or after it: an idea, a to-do from the user's own list, or one of their habits.
public enum Offer: Identifiable, Hashable, Sendable {
    case idea(IdeaID)
    /// Carries its text, because the shield can't read the list.
    case toDo(ToDo.ID, text: String)
    /// Carries its text for the same reason.
    case habit(Habit.ID, text: String)

    public enum ID: Hashable, Sendable {
        case idea(IdeaID)
        case toDo(ToDo.ID)
        case habit(Habit.ID)
    }

    public var id: ID {
        switch self {
        case .idea(let idea): .idea(idea)
        case .toDo(let id, _): .toDo(id)
        case .habit(let id, _): .habit(id)
        }
    }

    /// Plenty for Today and the shield, where a to-do or a habit is only copied. Its list keeps the whole text.
    private static let longestText = 200

    public init(_ toDo: ToDo) { self = .toDo(toDo.id, text: Self.beginning(of: toDo.text)) }
    public init(_ habit: Habit) { self = .habit(habit.id, text: Self.beginning(of: habit.text)) }

    private static func beginning(of text: String) -> String {
        let fits = text.index(text.startIndex, offsetBy: longestText + 1, limitedBy: text.endIndex) == nil
        return fits ? text : "\(text.prefix(longestText - 1))…"
    }
}

/// Written by hand, because the first version stored an idea as `{"idea": "drinkWater"}`.
extension Offer: Codable {
    private enum CodingKeys: CodingKey { case idea, toDo, habit, text }

    public init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        if let id = try values.decodeIfPresent(ToDo.ID.self, forKey: .toDo) {
            self = .toDo(id, text: try values.decode(String.self, forKey: .text))
        } else if let id = try values.decodeIfPresent(Habit.ID.self, forKey: .habit) {
            self = .habit(id, text: try values.decode(String.self, forKey: .text))
        } else {
            self = .idea(try values.decode(IdeaID.self, forKey: .idea))
        }
    }

    public func encode(to encoder: Encoder) throws {
        var values = encoder.container(keyedBy: CodingKeys.self)
        switch self {
        case .idea(let idea):
            try values.encode(idea, forKey: .idea)
        case .toDo(let id, let text):
            try values.encode(id, forKey: .toDo)
            try values.encode(text, forKey: .text)
        case .habit(let id, let text):
            try values.encode(id, forKey: .habit)
            try values.encode(text, forKey: .text)
        }
    }
}
