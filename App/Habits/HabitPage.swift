import AufblickCore
import SwiftUI

/// Everything about one habit: its name, its days and what was done so far.
///
/// In a `ScrollView`, because a `List` drops rows that left the screen, and Apple's audit then reports text that is complete.
struct HabitPage: View {
    let id: Habit.ID
    let model: TodayModel
    let now: Date
    let onDelete: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var draft = ""
    @State private var isRenaming = false
    /// The month the calendar shows, or `nil` for the current one.
    @State private var month: Month?
    @FocusState private var isNaming: Bool

    var body: some View {
        ScrollView {
            if let habit = model.agenda.habits[id] {
                content(habit, model.day(at: now)).padding()
            }
        }
        .background(Color(.systemGroupedBackground))
        .scrollDismissesKeyboard(.interactively)
        .navigationTitle(Text(.habitTitle))
        .navigationBarTitleDisplayMode(.inline)
    }

    private func content(_ habit: Habit, _ today: DayKey) -> some View {
        VStack(alignment: .leading, spacing: 24) {
            VStack(spacing: 0) {
                Group {
                    if isRenaming { nameField } else { name(habit.text) }
                }
                .font(.headline)
                .frame(minHeight: 44)
                .padding(.vertical, 6)
                Divider()
                doneToday(habit.isDone(on: today))
            }
            .card()
            section(.habitDays) {
                WeekdayPicker(chosen: habit.weekdays) { model.setWeekdays($0, of: id) }.card()
            }
            section(.habitDoneTitle) {
                let months = habit.months(until: today)
                let shown = min(max(month ?? months.upperBound, months.lowerBound), months.upperBound)
                VStack(alignment: .leading, spacing: 12) {
                    Text(streakText(habit.streak(on: today)))
                        .fontWeight(.semibold)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .accessibilityIdentifier("habitStreak")
                    Divider()
                    MonthHeader(month: shown, months: months) { month = $0 }
                    MonthCalendar(habit: habit, month: shown, today: today, week: Weekday.week).equatable()
                    // The circles can't grow with very large text, so this says it once more.
                    Text(.habitDoneInMonth(count: habit.doneCount(in: shown, until: today)))
                        .font(.subheadline)
                        .foregroundStyle(Theme.secondaryText)
                        .accessibilityIdentifier("doneInMonth")
                }
                .padding(.vertical, 12)
                .card()
            }
            Button(role: .destructive, action: onDelete) {
                Text(.habitDelete)
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .contentShape(.rect)
            }
            .accessibilityIdentifier("deleteHabit")
        }
    }

    /// Like the to-dos: a tap on the text edits it in place. The pencil says so.
    private func name(_ text: String) -> some View {
        Button {
            draft = text
            isRenaming = true
        } label: {
            HStack(spacing: 12) {
                Text(text)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                Image(systemName: "pencil")
                    .foregroundStyle(.tint)
                    .accessibilityHidden(true)
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityHint(Text(.habitRename))
        .accessibilityIdentifier("habitName")
    }

    private var nameField: some View {
        GrowingTextField(
            label: .habitRename, text: $draft, isFocused: $isNaming, identifier: "editHabitName",
            onSubmit: rename(to:), onLeave: { rename(to: draft) }
        )
        .onAppear { isNaming = true }
    }

    /// Also on days it isn't meant for: done anyway is done.
    private func doneToday(_ isDone: Bool) -> some View {
        Button {
            withAnimation(reduceMotion ? nil : .default) {
                if isDone { model.uncheckHabit(id) } else { model.checkHabit(id) }
            }
        } label: {
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                Image(systemName: isDone ? "checkmark.circle.fill" : "circle")
                    .imageScale(.large)
                    .foregroundStyle(isDone ? AnyShapeStyle(.tint) : AnyShapeStyle(Theme.secondaryText))
                    .accessibilityHidden(true)
                Text(.habitDoneToday)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(minHeight: 44)
            .padding(.vertical, 6)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isDone ? .isSelected : [])
        .accessibilityIdentifier("doneToday")
    }

    private func section(_ title: LocalizedStringResource, @ViewBuilder content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title)
                .font(.headline)
                .accessibilityAddTraits(.isHeader)
            content()
        }
    }

    /// "Times" and not "days", because it may be meant for one day a week.
    private func streakText(_ count: Int) -> LocalizedStringResource {
        switch count {
        case 0: .habitStreakNone
        case 1: .habitStreakOne
        default: .habitStreak(count: count)
        }
    }

    /// An emptied field gives the old name back.
    private func rename(to text: String) {
        guard isRenaming else { return }
        model.renameHabit(id, to: text)
        isRenaming = false
    }
}

/// Seven round buttons, or seven rows with very large text. The last day can't be taken away.
private struct WeekdayPicker: View {
    let chosen: Set<Weekday>
    let onChange: (Set<Weekday>) -> Void

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        if dynamicTypeSize.isAccessibilitySize {
            VStack(spacing: 0) {
                ForEach(Weekday.week, id: \.self) { day in
                    button(day) { isChosen in
                        HStack {
                            Text(verbatim: day.name).frame(maxWidth: .infinity, alignment: .leading)
                            Image(systemName: "checkmark")
                                .fontWeight(.semibold)
                                .foregroundStyle(.tint)
                                .opacity(isChosen ? 1 : 0)
                        }
                        .frame(minHeight: 44)
                    }
                }
            }
            .padding(.vertical, 6)
        } else {
            HStack(spacing: 0) {
                ForEach(Weekday.week, id: \.self) { day in
                    button(day) { isChosen in
                        // Chosen ones are filled and bold, so the color isn't the only difference.
                        Text(verbatim: day.letter)
                            .fontWeight(isChosen ? .bold : .regular)
                            .foregroundStyle(isChosen ? AnyShapeStyle(Color(.systemBackground)) : AnyShapeStyle(.primary))
                            .frame(width: 36, height: 36)
                            .background {
                                if isChosen { Circle().fill(.tint) } else { Circle().stroke(Theme.secondaryText) }
                            }
                            .frame(maxWidth: .infinity, minHeight: 44)
                    }
                }
            }
            .padding(.vertical, 10)
            // Next to the edge of the card, the circles need less room than text.
            .padding(.horizontal, -8)
        }
    }

    private func button(_ day: Weekday, label: (Bool) -> some View) -> some View {
        let isChosen = chosen.contains(day)
        return Button { onChange(chosen.symmetricDifference([day])) } label: { label(isChosen).contentShape(.rect) }
            .buttonStyle(.plain)
            .accessibilityLabel(Text(verbatim: day.name))
            .accessibilityAddTraits(isChosen ? .isSelected : [])
    }
}

/// Which month it is, and the ways to the others. Only those with something to see.
private struct MonthHeader: View {
    let month: Month
    let months: ClosedRange<Month>
    let onShow: (Month) -> Void

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        let title = Text(verbatim: month.title)
            .font(.headline)
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
            .accessibilityAddTraits(.isHeader)
            .accessibilityIdentifier("month")
        // Between the arrows, a long month has no room at the largest sizes.
        if dynamicTypeSize.isAccessibilitySize {
            VStack(spacing: 4) {
                title
                HStack { back; Spacer(); forward }
            }
        } else {
            HStack { back; title; forward }
        }
    }

    private var back: some View { arrow("chevron.backward", .habitMonthPrevious, month.previous) }
    private var forward: some View { arrow("chevron.forward", .habitMonthNext, month.next) }

    private func arrow(_ symbol: String, _ label: LocalizedStringResource, _ target: Month) -> some View {
        Button {
            onShow(target)
            AccessibilityNotification.Announcement(target.title).post()
        } label: {
            Image(systemName: symbol)
                .fontWeight(.semibold)
                .frame(minWidth: 44, minHeight: 44)
                .contentShape(.rect)
        }
        .disabled(!months.contains(target))
        .accessibilityLabel(Text(label))
    }
}

/// A month of circles. Only built again when one of its four values changes, never while someone scrolls.
private struct MonthCalendar: View, Equatable {
    let habit: Habit
    let month: Month
    let today: DayKey
    let week: [Weekday]

    var body: some View {
        Grid(horizontalSpacing: 0, verticalSpacing: 0) {
            GridRow {
                ForEach(week, id: \.self) { day in
                    Text(verbatim: day.letter)
                        .font(.footnote)
                        .foregroundStyle(Theme.secondaryText)
                        .frame(maxWidth: .infinity)
                }
            }
            .accessibilityHidden(true) // Every day says its weekday.
            ForEach(Array(month.weeks(startingOn: week[0]).enumerated()), id: \.offset) { _, days in
                GridRow {
                    ForEach(Array(days.enumerated()), id: \.offset) { _, day in
                        if let day {
                            DayCircle(day: day, state: habit.state(of: day, today: today), isToday: day == today)
                        } else {
                            Color.clear.frame(height: 1)
                        }
                    }
                }
            }
        }
        // Seven columns have no room for more.
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
    }
}

/// Filled when it was done, an empty circle when it wasn't, and only the number on all other days.
private struct DayCircle: View {
    let day: DayKey
    let state: DayState
    let isToday: Bool

    var body: some View {
        Text(verbatim: day.formatted(.dateTime.day(.defaultDigits)))
            .font(.subheadline)
            .fontWeight(isToday || state == .done ? .bold : .regular)
            .foregroundStyle(ink)
            .frame(width: 36, height: 36)
            .background {
                switch state {
                case .done: Circle().fill(.tint)
                case .open: Circle().stroke(Theme.secondaryText)
                case .rest, .ahead, .before: EmptyView()
                }
            }
            .padding(2)
            // A second ring, so nobody needs the color to find today.
            .overlay { if isToday { Circle().stroke(.tint, lineWidth: 2) } }
            .frame(maxWidth: .infinity, minHeight: 44)
            .spokenDay(day, state, isToday: isToday)
            .accessibilityIdentifier(isToday ? "calendarToday" : "calendarDay")
    }

    private var ink: AnyShapeStyle {
        switch state {
        case .done: AnyShapeStyle(Color(.systemBackground))
        case .open: AnyShapeStyle(.primary)
        case .rest, .ahead, .before: AnyShapeStyle(Theme.secondaryText)
        }
    }
}

#if DEBUG
#Preview {
    @Previewable @State var model = DebugScene.makeToday(habits: .many)
    NavigationStack { HabitPage(id: model.agenda.habits.items[0].id, model: model, now: .now) {} }
}
#endif
