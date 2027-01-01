/// Days in a row on which something was finished.
public struct Streak: Equatable, Sendable {
    public struct Day: Equatable, Identifiable, Sendable {
        public let day: DayKey
        /// Only `done`, `open` or, before the very first one, `before`.
        public let state: DayState

        public var id: DayKey { day }
    }

    /// Up to today, or up to yesterday as long as today is open: today can't end it.
    public let current: Int
    public let longest: Int
    /// The last seven days. Today is the last one.
    public let week: [Day]

    init(days: Set<DayKey>, today: DayKey) {
        guard let end = today.number else {
            (current, longest, week) = (0, 0, [])
            return
        }
        // Days to come are left over from a clock that was ahead. They count once they're there.
        let numbers = Set(days.compactMap(\.number).filter { $0 <= end })
        func length(upTo last: Int) -> Int {
            var first = last
            while numbers.contains(first) { first -= 1 }
            return last - first
        }
        current = length(upTo: numbers.contains(end) ? end : end - 1)
        longest = numbers.filter { !numbers.contains($0 + 1) }.map(length).max() ?? 0
        week = (end - 6...end).map { number in
            let isBefore = number < min(numbers.min() ?? end, end)
            return Day(day: DayKey(number: number), state: numbers.contains(number) ? .done : isBefore ? .before : .open)
        }
    }
}
