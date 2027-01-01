import AufblickCore
import Foundation

nonisolated extension Weekday {
    /// In the order of the user's weeks.
    static var week: [Weekday] { week(startingOn: Weekday(rawValue: Calendar.autoupdatingCurrent.firstWeekday) ?? .monday) }

    var name: String { Calendar.autoupdatingCurrent.standaloneWeekdaySymbols[rawValue - 1] }
    var shortName: String { Calendar.autoupdatingCurrent.shortStandaloneWeekdaySymbols[rawValue - 1] }
    var letter: String { Calendar.autoupdatingCurrent.veryShortStandaloneWeekdaySymbols[rawValue - 1] }
}

extension DayKey {
    /// "Monday, January 4" in the user's language.
    var spoken: String { formatted(.dateTime.weekday(.wide).month(.wide).day()) }

    /// A day is one of the Gregorian calendar, whatever calendar the iPhone shows.
    func formatted(_ style: Date.FormatStyle) -> String {
        var style = style
        style.calendar = Calendar(identifier: .gregorian)
        style.timeZone = .gmt
        return noon(in: .gmt).map { $0.formatted(style) } ?? value
    }
}

extension Month {
    var title: String { firstDay.formatted(.dateTime.month(.wide).year()) }
}

extension DayState {
    /// What VoiceOver says after the day. Nothing where there's nothing to say, and never that something was missed.
    var spoken: LocalizedStringResource? {
        switch self {
        case .done: .daysDone
        case .open: .daysOpen
        case .rest: .daysRest
        case .ahead, .before: nil
        }
    }
}
