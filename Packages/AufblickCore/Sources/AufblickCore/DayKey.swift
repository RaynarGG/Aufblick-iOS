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
