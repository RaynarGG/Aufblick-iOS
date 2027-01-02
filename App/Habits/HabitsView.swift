import AufblickCore
import SwiftUI

/// The streak, and the user's own habits: those for today first, then the ones for other days. Nothing here counts what wasn't done.
struct HabitsView: View {
    let model: TodayModel
    let now: Date

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var path: [Habit.ID] = []
    /// The latest new one. The list scrolls to it.
    @State private var added: Habit.ID?
    @State private var suggestion: String?
    @FocusState private var isAdding: Bool

    /// The rows are 44 pt high already, so the list looks like the to-dos.
    private static let rowInsets = EdgeInsets(top: 6, leading: 16, bottom: 6, trailing: 16)

    private var habits: HabitList { model.agenda.habits }

    var body: some View {
        let today = model.day(at: now)
        let forToday = habits.meant(for: today), forOtherDays = habits.notMeant(for: today)
        NavigationStack(path: $path) {
            ScrollViewReader { list in
                // The field below stays the same one when the first habit comes, so the keyboard does too.
                ZStack {
                    if habits.items.isEmpty, model.habitTrouble != .unreadable {
                        empty
                    } else {
                        List {
                            if model.habitTrouble != nil { Section { notice } }
                            Section { streak }
                            if !forToday.isEmpty { section(.tabToday, forToday, today) }
                            if !forOtherDays.isEmpty { section(.habitsOtherDays, forOtherDays, today) }
                        }
                    }
                }
                .navigationTitle(Text(.habitsTitle))
                // A large title doesn't wrap, and the German one would end in dots.
                .navigationBarTitleDisplayMode(dynamicTypeSize.isAccessibilitySize ? .inline : .large)
                .navigationDestination(for: Habit.ID.self) { id in
                    HabitPage(id: id, model: model, now: now) {
                        path = []
                        delete(id)
                    }
                }
                .scrollDismissesKeyboard(.interactively)
                .animation(reduceMotion ? nil : .default, value: habits)
                .safeAreaInset(edge: .bottom, spacing: 0) { footer }
                .onChange(of: added) { _, added in
                    guard let added else { return }
                    withAnimation(reduceMotion ? nil : .default) { list.scrollTo(added, anchor: .bottom) }
                }
            }
        }
        .onDisappear(perform: model.forgetDeletedHabits)
    }

    @ViewBuilder
    private var notice: some View {
        if let trouble = model.habitTrouble {
            ListNotice(trouble == .unreadable ? .habitsUnreadable : .habitsNotSaved, identifier: "habitNotice")
        }
    }

    @ViewBuilder
    private var streak: some View {
        if model.streakTrouble != .unreadable { StreakCard(streak: model.streak(at: now)) }
        if let trouble = model.streakTrouble {
            ListNotice(trouble == .unreadable ? .streakUnreadable : .streakNotSaved, identifier: "streakNotice")
        }
    }

    private func section(_ title: LocalizedStringResource, _ shown: [Habit], _ today: DayKey) -> some View {
        Section {
            ForEach(shown) { habit in
                HabitRow(habit: habit, today: today, model: model, move: { move(habit.id, by: $0, among: shown) }) {
                    path = [habit.id]
                }
            }
            .onDelete { $0.map { shown[$0].id }.forEach(delete) }
            .onMove { model.moveHabits(from: $0, to: $1, among: shown.map(\.id)) }
            .listRowInsets(Self.rowInsets)
        } header: {
            Text(title)
        }
    }

    /// Only VoiceOver uses this, and it would say nothing about the new place. At either end it says where the habit still is.
    private func move(_ id: Habit.ID, by steps: Int, among shown: [Habit]) {
        let ids = shown.map(\.id)
        model.moveHabit(id, by: steps, among: ids)
        if let place = habits.items.map(\.id).filter(ids.contains).firstIndex(of: id) {
            announce(.todosPlace(place: place + 1, count: ids.count))
        }
    }

    /// Ideas to begin with. A tap only writes one into the field, so nobody gets a habit they didn't say yes to.
    private var empty: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                if model.habitTrouble != nil { notice.padding(.vertical, 12).card() }
                streak.padding(.vertical, 12).card()
                VStack(spacing: 8) {
                    WaddleView(pose: .friendly)
                        .frame(height: 140)
                    Text(.habitsEmptyTitle)
                        .font(.title3.weight(.semibold))
                        .accessibilityAddTraits(.isHeader)
                    Text(.habitsEmptyMessage)
                        .font(.subheadline)
                        .foregroundStyle(Theme.secondaryText)
                }
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
                VStack(alignment: .leading, spacing: 12) {
                    Text(.habitsSuggestTitle)
                        .font(.headline)
                        .accessibilityAddTraits(.isHeader)
                    VStack(spacing: 0) {
                        suggestion(.habitsSuggestWalk)
                        Divider()
                        suggestion(.habitsSuggestRead)
                        Divider()
                        suggestion(.habitsSuggestTidy)
                    }
                    .card()
                }
            }
            .padding()
        }
        .background(Color(.systemGroupedBackground))
    }

    private func suggestion(_ text: LocalizedStringResource) -> some View {
        Button { suggestion = String(localized: text) } label: {
            Text(text)
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, minHeight: 56, alignment: .leading)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityHint(Text(.habitsSuggestHint))
        .accessibilityIdentifier("suggestion")
    }

    /// Always in reach of the thumb, however long the list gets.
    private var footer: some View {
        VStack(spacing: 8) {
            if habits.canUndoDelete {
                UndoRow(.habitsDeleted, identifier: "undoDeleteHabit", action: model.undoDeleteHabit)
                    .padding(.horizontal, 16)
            }
            AddField(.habitsAdd, identifier: "addHabit", isFocused: $isAdding, suggestion: $suggestion, onAdd: add)
                .background(Color(.secondarySystemGroupedBackground), in: .rect(cornerRadius: 20))
        }
        .padding(.horizontal)
        .padding(.vertical, 8)
        .background(Color(.systemGroupedBackground))
    }

    private func add(_ text: String) {
        model.addHabit(text)
        added = habits.items.last?.id
        announce(.habitsAdded)
    }

    private func delete(_ id: Habit.ID) {
        model.deleteHabit(id)
        announce(.habitsDeleted)
    }
}

/// A habit with its circle, if it's meant for today or done anyway. A tap on its text opens its page.
private struct HabitRow: View {
    let habit: Habit
    let today: DayKey
    let model: TodayModel
    let move: (Int) -> Void
    let onOpen: () -> Void

    var body: some View {
        let isDone = habit.isDone(on: today)
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            // On other days, an empty circle would ask for something that nobody planned.
            if habit.isMeant(for: today) || isDone {
                CheckButton(title: habit.text, isDone: isDone) {
                    if isDone { model.uncheckHabit(habit.id) } else { model.checkHabit(habit.id) }
                }
            }
            Button(action: onOpen) {
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(habit.text).foregroundStyle(isDone ? Theme.secondaryText : .primary)
                        if habit.weekdays.count < 7 {
                            Text(verbatim: names(\.shortName))
                                .font(.subheadline)
                                .foregroundStyle(Theme.secondaryText)
                                .accessibilityLabel(Text(verbatim: names(\.name)))
                        }
                    }
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                    Image(systemName: "chevron.forward")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(Theme.secondaryText)
                        .accessibilityHidden(true)
                }
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("openHabit")
            .accessibilityAction(named: Text(.todosMoveUp)) { move(-1) }
            .accessibilityAction(named: Text(.todosMoveDown)) { move(1) }
        }
    }

    private func names(_ name: KeyPath<Weekday, String>) -> String {
        Weekday.week.filter(habit.weekdays.contains).map { $0[keyPath: name] }.joined(separator: ", ")
    }
}

#if DEBUG
#Preview("Habits") { HabitsView(model: DebugScene.makeToday(habits: .many), now: .now) }
#Preview("Empty") { HabitsView(model: DebugScene.makeToday(), now: .now) }
#endif
