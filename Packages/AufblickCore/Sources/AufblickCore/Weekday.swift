/// Numbered like in `Calendar`.
public enum Weekday: Int, CaseIterable, Codable, Hashable, Sendable {
    case sunday = 1, monday, tuesday, wednesday, thursday, friday, saturday

    /// All seven, beginning with the one that weeks start with for the user.
    public static func week(startingOn first: Weekday) -> [Weekday] {
        let start = first.rawValue - 1
        return Array(allCases[start...] + allCases[..<start])
    }
}
