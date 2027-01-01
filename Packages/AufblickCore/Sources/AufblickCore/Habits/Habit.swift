import Foundation

/// Something the user wants to do again and again. It starts anew every day by itself.
public struct Habit: Identifiable, Hashable, Sendable {
    /// Which weekdays it's meant for, from a certain day on.
    private struct Schedule: Hashable, Codable, Sendable {
        let from: DayKey
        /// Numbers, because one that nobody knows mustn't make the whole habit unreadable.
        let weekdays: [Int]

        var days: Set<Weekday> {
            let known = Set(weekdays.compactMap(Weekday.init(rawValue:)))
            return known.isEmpty ? Set(Weekday.allCases) : known
        }
    }

    public let id: UUID
    public internal(set) var text: String
    /// Days before it was written down can't be missed.
    let start: DayKey
    /// The earlier ones stay, so that other weekdays never make past days look missed.
    private var schedules: [Schedule]
    private(set) var done: Set<DayKey> = []

    init(id: UUID = UUID(), text: String, start: DayKey) {
        self.id = id
        self.text = text
        self.start = start
        schedules = []
    }

    /// What someone chose last. It counts from today on.
    public var weekdays: Set<Weekday> { schedules.last?.days ?? Set(Weekday.allCases) }

    public func isMeant(for day: DayKey) -> Bool { day.weekday.map(weekdays.contains) ?? false }
    public func isDone(on day: DayKey) -> Bool { done.contains(day) }

    private func wasMeant(for day: DayKey) -> Bool {
        guard let weekday = day.weekday else { return false }
        // Before the first change, it was meant for every day.
        return schedules.last { $0.from <= day }?.days.contains(weekday) ?? true
    }

    mutating func setWeekdays(_ weekdays: Set<Weekday>, from today: DayKey) {
        guard !weekdays.isEmpty, weekdays != self.weekdays else { return }
        // Several changes on one day are one, and a clock that was ahead left nothing to keep.
        schedules.removeAll { $0.from >= today }
        // On its first day, there's no past to keep.
        let from = today <= start ? min(today, start) : today
        schedules.append(Schedule(from: from, weekdays: weekdays.map(\.rawValue).sorted()))
    }

    mutating func check(on day: DayKey) { done.insert(day) }
    mutating func uncheck(on day: DayKey) { done.remove(day) }

    // MARK: Looking back

    public func state(of day: DayKey, today: DayKey) -> DayState {
        if day > today { return .ahead }
        if isDone(on: day) { return .done }
        if day < min(start, today) { return .before }
        return (day == today ? isMeant(for: day) : wasMeant(for: day)) ? .open : .rest
    }

    /// The days it was meant for and done, one after the other. An open today doesn't end it, other days don't either, and they
    /// count if it was done anyway.
    public func streak(on today: DayKey) -> Int {
        guard var number = today.number, let first = ([start] + done).compactMap(\.number).min() else { return 0 }
        var streak = 0
        while number >= first {
            let day = DayKey(number: number)
            switch state(of: day, today: today) {
            case .done: streak += 1
            case .open where day != today: return streak
            case .open, .rest, .ahead, .before: break
            }
            number -= 1
        }
        return streak
    }

    /// From where there is something to see up to today's.
    public func months(until today: DayKey) -> ClosedRange<Month> {
        let first = min(([start] + done.filter { $0.number != nil }).min() ?? today, today)
        return Month(of: first)...Month(of: today)
    }

    public func doneCount(in month: Month, until today: DayKey) -> Int {
        done.count { $0 <= today && $0.number != nil && Month(of: $0) == month }
    }
}

extension Habit: Codable {
    private enum CodingKeys: CodingKey { case id, text, start, schedules, done }

    public init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        id = try values.decode(UUID.self, forKey: .id)
        text = try values.decode(String.self, forKey: .text)
        start = try values.decode(DayKey.self, forKey: .start)
        schedules = try values.decode([Schedule].self, forKey: .schedules)
        done = try values.decode(Set<DayKey>.self, forKey: .done)
    }

    public func encode(to encoder: any Encoder) throws {
        var values = encoder.container(keyedBy: CodingKeys.self)
        try values.encode(id, forKey: .id)
        try values.encode(text, forKey: .text)
        try values.encode(start, forKey: .start)
        try values.encode(schedules, forKey: .schedules)
        try values.encode(done.sorted(), forKey: .done)
    }
}
