import AufblickCore
import SwiftUI

/// How many days in a row something was finished, with the last seven of them. An empty circle is all that says about a day without.
struct StreakCard: View {
    let streak: Streak

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 2) {
                Text(streak.title ?? .streakNone)
                    .font(streak.title == nil ? .headline : .title2.weight(.semibold))
                // With one day, there's nothing to compare yet.
                if streak.longest > 1 {
                    Text(.streakLongest(count: streak.longest))
                        .font(.subheadline)
                        .foregroundStyle(Theme.secondaryText)
                }
            }
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("streak")
            HStack(spacing: 0) {
                ForEach(streak.week) { StreakDay(day: $0, isToday: $0.id == streak.week.last?.id) }
            }
            // Seven columns have no room for more, and the text above says what matters.
            .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, 4)
    }
}

private struct StreakDay: View {
    let day: Streak.Day
    let isToday: Bool

    var body: some View {
        VStack(spacing: 6) {
            Text(verbatim: day.day.weekday?.letter ?? "")
                .font(.footnote)
                .fontWeight(isToday ? .bold : .regular)
                .foregroundStyle(isToday ? .primary : Theme.secondaryText)
            Image(systemName: symbol)
                .font(.title2)
                .foregroundStyle(day.state == .done ? AnyShapeStyle(.tint) : AnyShapeStyle(Theme.secondaryText))
            // So that today isn't only a matter of weight.
            Circle()
                .fill(isToday ? AnyShapeStyle(.primary) : AnyShapeStyle(.clear))
                .frame(width: 5, height: 5)
        }
        .frame(maxWidth: .infinity)
        .spokenDay(day.day, day.state, isToday: isToday)
        .accessibilityIdentifier("streakDay")
    }

    private var symbol: String {
        switch day.state {
        case .done: "checkmark.circle.fill"
        // Before the first day, nothing was open.
        case .before: "circle.dotted"
        case .open, .rest, .ahead: "circle"
        }
    }
}

extension Streak {
    /// `nil` without one, because then there's nothing to say, least of all that it's over.
    var title: LocalizedStringResource? {
        switch current {
        case 0: nil
        case 1: .streakOne
        default: .streakDays(count: current)
        }
    }
}

#if DEBUG
#Preview { List { StreakCard(streak: DebugScene.makeToday(streak: .days(3)).streak(at: .now)) } }
#Preview("None") { List { StreakCard(streak: DebugScene.makeToday().streak(at: .now)) } }
#endif
