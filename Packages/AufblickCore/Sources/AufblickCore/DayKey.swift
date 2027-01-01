import Foundation

/// A calendar day in the user's time zone, stored as `yyyy-MM-dd` so it survives time-zone changes.
public struct DayKey: Hashable, Codable, Comparable, Sendable {
    public let value: String

    /// Only the time zone of `calendar` counts, so switching to another calendar system keeps the day.
    public init(_ date: Date, calendar: Calendar) {
        var gregorian = Calendar(identifier: .gregorian)
        gregorian.timeZone = calendar.timeZone
        let parts = gregorian.dateComponents([.year, .month, .day], from: date)
        value = String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
    }

    public init(value: String) {
        self.value = value
    }

    /// Whether something recorded on this day still counts now.
    ///
    /// Tomorrow counts too: after a flight west, or when the clock is set back, the same day begins
    /// again. Anything later comes from a wrong clock and must not lock anyone out.
    func counts(at now: Date, calendar: Calendar) -> Bool {
        let tomorrow = calendar.date(byAdding: .day, value: 1, to: now) ?? now
        return self == DayKey(now, calendar: calendar) || self == DayKey(tomorrow, calendar: calendar)
    }

    public static func < (lhs: DayKey, rhs: DayKey) -> Bool {
        lhs.value < rhs.value
    }

    // Encoded as a plain string to keep the stored JSON readable.
    public init(from decoder: Decoder) throws {
        value = try decoder.singleValueContainer().decode(String.self)
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(value)
    }
}

// Counted without a time zone, so no day is ever skipped or there twice.
extension DayKey {
    /// Days since January 1, 1970, or `nil` if this is no date, which only damaged data can contain.
    var number: Int? {
        let parts = value.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return nil }
        // Howard Hinnant's `days_from_civil`: years begin in March, so the leap day is the last one.
        let year = parts[1] > 2 ? parts[0] : parts[0] - 1
        let dayOfYear = (153 * (parts[1] + (parts[1] > 2 ? -3 : 9)) + 2) / 5 + parts[2] - 1
        let number = 365 * year + year / 4 - year / 100 + year / 400 + dayOfYear - 719_468
        return DayKey(number: number) == self ? number : nil
    }

    init(number: Int) {
        let days = number + 719_468
        let era = days / 146_097, dayOfEra = days % 146_097
        let yearOfEra = (dayOfEra - dayOfEra / 1_460 + dayOfEra / 36_524 - dayOfEra / 146_096) / 365
        let dayOfYear = dayOfEra - (365 * yearOfEra + yearOfEra / 4 - yearOfEra / 100)
        let month = (5 * dayOfYear + 2) / 153, isNextYear = month >= 10
        self.init(
            year: yearOfEra + era * 400 + (isNextYear ? 1 : 0), month: month + (isNextYear ? -9 : 3),
            day: dayOfYear - (153 * month + 2) / 5 + 1)
    }

    init(year: Int, month: Int, day: Int) {
        func padded(_ number: Int, _ width: Int) -> String {
            let digits = String(number)
            return String(repeating: "0", count: max(0, width - digits.count)) + digits
        }
        self.init(value: "\(padded(year, 4))-\(padded(month, 2))-\(padded(day, 2))")
    }

    /// January 1, 1970 was a Thursday.
    public var weekday: Weekday? { number.flatMap { Weekday(rawValue: ($0 + 4) % 7 + 1) } }

    /// Noon of this day, to write it in the user's language. At midnight, some time zones skip an hour.
    public func noon(in timeZone: TimeZone) -> Date? {
        var gregorian = Calendar(identifier: .gregorian)
        gregorian.timeZone = timeZone
        let parts = value.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return nil }
        return gregorian.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2], hour: 12))
    }
}
