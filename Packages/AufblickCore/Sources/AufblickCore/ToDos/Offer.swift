import Foundation

/// Something to do instead of opening an app, or after it: an idea, or a to-do the user picked from their own list.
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

    /// Plenty for a plan on Today and the shield, where a to-do is only copied. The list keeps the whole text.
    private static let longestText = 200

    public init(_ toDo: ToDo) {
        let text = toDo.text
        let fits = text.index(text.startIndex, offsetBy: Self.longestText + 1, limitedBy: text.endIndex) == nil
        self = .toDo(toDo.id, text: fits ? text : "\(text.prefix(Self.longestText - 1))…")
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
