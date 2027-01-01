import Foundation

/// How a day looks in a calendar. None of them is a failure: a missed one is just empty.
public enum DayState: Sendable {
    case done
    /// Nothing was done, today or on an earlier day.
    case open
    /// The habit isn't meant for this day.
    case rest
    /// Still to come.
    case ahead
    /// Before it all began.
    case before
}

/// A month of the Gregorian calendar, like the days.
public struct Month: Hashable, Comparable, Strideable, Sendable {
    /// Months since the year 0, so that the next one is always one more.
    private let number: Int

    private init(number: Int) { self.number = number }

    /// Damaged data counts as the very first month.
    public init(of day: DayKey) {
        let parts = day.value.split(separator: "-").compactMap { Int($0) }
        number = day.number == nil ? 0 : parts[0] * 12 + parts[1] - 1
    }

    public var next: Month { advanced(by: 1) }
    public var previous: Month { advanced(by: -1) }
    public func advanced(by months: Int) -> Month { Month(number: number + months) }
    public func distance(to other: Month) -> Int { other.number - number }

    public var firstDay: DayKey { DayKey(year: number / 12, month: number % 12 + 1, day: 1) }

    public var days: [DayKey] {
        guard let first = firstDay.number, let end = next.firstDay.number else { return [] }
        return (first..<end).map(DayKey.init(number:))
    }

    /// Rows of seven days. `nil` stands where a neighboring month would be.
    public func weeks(startingOn first: Weekday) -> [[DayKey?]] {
        let days = days
        guard let weekday = days.first?.weekday else { return [] }
        var cells: [DayKey?] = Array(repeating: nil, count: (weekday.rawValue - first.rawValue + 7) % 7) + days
        cells += Array(repeating: nil, count: (7 - cells.count % 7) % 7)
        return stride(from: 0, to: cells.count, by: 7).map { Array(cells[$0..<$0 + 7]) }
    }
}
