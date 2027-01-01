import Foundation

/// The days on which the user finished something: an idea, a to-do or a habit. Sessions, breaks and the budget don't matter.
///
/// The days stay for good. What was finished is only known for today and yesterday, so that it can be taken back, and never with
/// its text.
public struct DayRecord: Equatable, Sendable {
    private enum Change: Equatable { case add(String, DayKey), takeBack(String, DayKey) }

    public private(set) var days: Set<DayKey> = []
    private var recent: [DayKey: Set<String>] = [:]
    /// Whether the days from before there was a streak were added already.
    private(set) var knowsEarlier = false
    /// The stored days can't be read yet. `read` ends that.
    public private(set) var isUnread = false
    /// What happened meanwhile.
    private var changes: [Change] = []

    public init() {}

    public static var unread: DayRecord {
        var record = DayRecord()
        record.isUnread = true
        return record
    }

    /// How many things were finished on this day. Only known for today and yesterday.
    public func count(on day: DayKey) -> Int { recent[day]?.count ?? 0 }

    mutating func add(_ thing: Offer.ID, on day: DayKey) { make(.add(thing.name, day)) }

    /// Also takes back the day, unless something else was finished then. What isn't known to be finished on it takes nothing back.
    mutating func takeBack(_ thing: Offer.ID, on day: DayKey) { make(.takeBack(thing.name, day)) }

    /// - Parameter earlier: What was finished before there was a streak, as far as it's still known.
    mutating func addEarlier(_ earlier: [(thing: Offer.ID, day: DayKey)], isAll: Bool) {
        guard !knowsEarlier else { return }
        for (thing, day) in earlier { add(thing, on: day) }
        knowsEarlier = isAll
    }

    /// For a record that couldn't be read at first: what happened meanwhile happens to the stored one.
    public mutating func read(_ stored: DayRecord) {
        let changes = changes
        self = stored
        changes.forEach { make($0) }
    }

    private mutating func make(_ change: Change) {
        if isUnread { changes.append(change) }
        switch change {
        case .add(let thing, let day):
            days.insert(day)
            recent[day, default: []].insert(thing)
        case .takeBack(let thing, let day):
            guard recent[day]?.remove(thing) != nil, recent[day]?.isEmpty == true else { return }
            recent[day] = nil
            days.remove(day)
        }
    }

    /// Flying west brings yesterday back. What is older can't be taken back any more, so nobody needs to know what it was.
    mutating func forget(on today: DayKey) {
        guard let number = today.number else { return }
        recent = recent.filter { ($0.key.number ?? 0) >= number - 1 }
    }

    public func streak(on today: DayKey) -> Streak { Streak(days: days, today: today) }
}

private extension Offer.ID {
    /// Without any text.
    var name: String {
        switch self {
        case .idea(let id): "idea.\(id.rawValue)"
        case .toDo(let id): "toDo.\(id.uuidString)"
        case .habit(let id): "habit.\(id.uuidString)"
        }
    }
}

extension DayRecord: Codable {
    private enum CodingKeys: CodingKey { case days, recent, knowsEarlier }

    /// Fails without the days, so that nobody writes over a streak that can't be read. Everything else may be missing.
    public init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        days = try values.decode(Set<DayKey>.self, forKey: .days)
        let recent = (try? values.decode([String: Set<String>].self, forKey: .recent)) ?? [:]
        self.recent = Dictionary(uniqueKeysWithValues: recent.map { (DayKey(value: $0.key), $0.value) })
        knowsEarlier = (try? values.decode(Bool.self, forKey: .knowsEarlier)) ?? false
    }

    public func encode(to encoder: any Encoder) throws {
        var values = encoder.container(keyedBy: CodingKeys.self)
        try values.encode(days.sorted(), forKey: .days)
        try values.encode(
            Dictionary(uniqueKeysWithValues: recent.map { ($0.key.value, $0.value.sorted()) }), forKey: .recent)
        try values.encode(knowsEarlier, forKey: .knowsEarlier)
    }
}
