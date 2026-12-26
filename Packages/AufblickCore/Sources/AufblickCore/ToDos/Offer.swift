import Foundation

/// Something Today offers instead of opening an app: an idea, or a to-do from the user's own list.
public enum Offer: Identifiable, Hashable, Sendable {
    case idea(IdeaID)
    /// Carries its text, because the shield can't read the list.
    case toDo(ToDo.ID, text: String)

    public enum ID: Hashable, Sendable {
        case idea(IdeaID)
        case toDo(ToDo.ID)
    }

    public var id: ID {
        switch self {
        case .idea(let idea): .idea(idea)
        case .toDo(let id, _): .toDo(id)
        }
    }

    public init(_ toDo: ToDo) {
        self = .toDo(toDo.id, text: toDo.text)
    }
}

/// Written by hand, because the first version stored an idea as `{"idea": "drinkWater"}`.
extension Offer: Codable {
    private enum CodingKeys: CodingKey { case idea, toDo, text }

    public init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        if let id = try values.decodeIfPresent(ToDo.ID.self, forKey: .toDo) {
            self = .toDo(id, text: try values.decode(String.self, forKey: .text))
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
        }
    }
}
