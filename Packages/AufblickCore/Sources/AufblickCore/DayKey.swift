import Foundation

/// A calendar day in the user's time zone, stored as `yyyy-MM-dd` so it survives time-zone changes.
public struct DayKey: Hashable, Codable, Comparable, Sendable {
    public let value: String

    public init(_ date: Date, calendar: Calendar) {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        value = String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
    }

    public init(value: String) {
        self.value = value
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
